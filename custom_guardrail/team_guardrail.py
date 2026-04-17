"""
Team-based Bedrock Guardrail Plugin for LiteLLM Proxy.

Applies guardrails based on team metadata set via the LiteLLM Admin UI.
No Terraform changes or redeployments needed for team management.

Resolution order (layered / stacked):
  1. BASE_GUARDRAIL_LEVEL — org-wide baseline applied to ALL teams
  2. Team metadata — one of:
     a) {"guardrail_level": "strict"} — named level from GUARDRAIL_LEVELS
     b) {"guardrail_id": "xxx", "guardrail_version": "1"} — direct Bedrock ID

Both layers are applied in sequence. If either blocks, the request is stopped.

Environment variables:
  GUARDRAIL_LEVELS: JSON mapping of level name -> list of guardrail configs
    Example: {"standard": [{"guardrailIdentifier": "xxx", "guardrailVersion": "1"}],
              "strict":   [{"guardrailIdentifier": "yyy", "guardrailVersion": "1"}]}
  BASE_GUARDRAIL_LEVEL: Default level applied to all teams (e.g. "standard")
  AWS_REGION: AWS region for Bedrock Runtime client (default: "us-east-1")

Team metadata examples:
  Named level:  {"guardrail_level": "strict"}
  Direct ID:    {"guardrail_id": "abc123", "guardrail_version": "1"}
  Both at once: {"guardrail_level": "strict", "guardrail_id": "abc123", "guardrail_version": "1"}
  None set:     {} — only BASE_GUARDRAIL_LEVEL is applied
"""

import asyncio
import json
import os
from typing import Any, Dict, List, Optional

import boto3
from litellm._logging import verbose_proxy_logger
from litellm.integrations.custom_guardrail import CustomGuardrail
from litellm.proxy._types import UserAPIKeyAuth

GuardrailConfig = Dict[str, str]


class TeamBedrockGuardrail(CustomGuardrail):
    def __init__(self, **kwargs):
        super().__init__(**kwargs)

        levels_json = os.environ.get("GUARDRAIL_LEVELS", "{}")
        self.guardrail_levels: Dict[str, List[GuardrailConfig]] = json.loads(
            levels_json
        )

        self.base_level = os.environ.get("BASE_GUARDRAIL_LEVEL", "")

        aws_region = os.environ.get("AWS_REGION", "us-east-1")
        self.bedrock_client = boto3.client(
            "bedrock-runtime", region_name=aws_region
        )

        verbose_proxy_logger.info(
            "TeamBedrockGuardrail initialized. "
            f"Available levels: {list(self.guardrail_levels.keys())}, "
            f"Base level: {self.base_level or '(none)'}"
        )

    def _resolve_guardrails(
        self, metadata: Optional[Dict[str, Any]]
    ) -> List[GuardrailConfig]:
        """Build the layered guardrail list from base level + team metadata."""
        guardrails: List[GuardrailConfig] = []
        meta = metadata if isinstance(metadata, dict) else {}

        # Layer 1: Org-wide base level (always applied if configured)
        if self.base_level and self.base_level in self.guardrail_levels:
            guardrails.extend(self.guardrail_levels[self.base_level])

        # Layer 2a: Named level from team metadata
        team_level = meta.get("guardrail_level")
        if team_level and team_level in self.guardrail_levels:
            guardrails.extend(self.guardrail_levels[team_level])

        # Layer 2b: Direct guardrail ID from team metadata
        direct_id = meta.get("guardrail_id")
        if direct_id:
            guardrails.append({
                "guardrailIdentifier": direct_id,
                "guardrailVersion": meta.get("guardrail_version", "DRAFT"),
            })

        return guardrails

    def _extract_text_content(
        self, messages: List[Dict[str, Any]]
    ) -> List[Dict[str, Any]]:
        content_items = []
        for msg in messages:
            raw = msg.get("content")
            if isinstance(raw, str) and raw.strip():
                content_items.append({"text": {"text": raw}})
            elif isinstance(raw, list):
                for part in raw:
                    if isinstance(part, dict) and isinstance(
                        part.get("text"), str
                    ):
                        text = part["text"].strip()
                        if text:
                            content_items.append({"text": {"text": text}})
        return content_items

    def _call_apply_guardrail(
        self,
        guardrail_config: GuardrailConfig,
        content: List[Dict[str, Any]],
    ) -> Dict[str, Any]:
        return self.bedrock_client.apply_guardrail(
            guardrailIdentifier=guardrail_config["guardrailIdentifier"],
            guardrailVersion=guardrail_config["guardrailVersion"],
            source="INPUT",
            content=content,
        )

    async def async_pre_call_hook(
        self,
        user_api_key_dict: UserAPIKeyAuth,
        cache: Any,
        data: dict,
        call_type: str,
    ) -> None:
        team_id = getattr(user_api_key_dict, "team_id", None)
        metadata = getattr(user_api_key_dict, "metadata", None)
        guardrails = self._resolve_guardrails(metadata)

        if not guardrails:
            verbose_proxy_logger.debug(
                f"TeamBedrockGuardrail: no guardrails for team={team_id}, skipping"
            )
            return

        messages = data.get("messages", [])
        content_items = self._extract_text_content(messages)

        if not content_items:
            return

        guardrail_ids = [g["guardrailIdentifier"] for g in guardrails]
        verbose_proxy_logger.info(
            f"TeamBedrockGuardrail: applying {len(guardrails)} guardrail(s) "
            f"{guardrail_ids} for team={team_id}"
        )

        for guardrail_config in guardrails:
            response = await asyncio.to_thread(
                self._call_apply_guardrail, guardrail_config, content_items
            )

            if response.get("action") == "GUARDRAIL_INTERVENED":
                blocked_text = "Content blocked by guardrail"
                outputs = response.get("outputs", [])
                if outputs and isinstance(outputs[0], dict):
                    blocked_text = outputs[0].get("text", blocked_text)

                verbose_proxy_logger.warning(
                    f"TeamBedrockGuardrail: BLOCKED by "
                    f"{guardrail_config['guardrailIdentifier']} "
                    f"(team={team_id}) — {blocked_text}"
                )
                raise Exception(blocked_text)
