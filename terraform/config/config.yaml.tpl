model_list:
  - model_name: claude-sonnet
    litellm_params:
      model: bedrock/us.anthropic.claude-sonnet-4-5-20250929-v1:0
      aws_region_name: ${aws_region}

  - model_name: claude-haiku
    litellm_params:
      model: bedrock/us.anthropic.claude-haiku-4-5-20251001-v1:0
      aws_region_name: ${aws_region}

litellm_settings:
  drop_params: true
  num_retries: 3
%{ if enable_redis ~}
  cache: true
  cache_params:
    type: redis
    host: ${redis_host}
    port: ${redis_port}
    password: ${redis_password}
%{ endif ~}
%{ if enable_rds ~}

general_settings:
  store_model_in_db: true
  store_prompts_in_spend_logs: true

environment_variables:
  STORE_MODEL_IN_DB: "True"
%{ endif ~}

%{ if enable_guardrail ~}
guardrails:
  - guardrail_name: "team-guardrail"
    litellm_params:
      guardrail: team_guardrail.TeamBedrockGuardrail
      mode: "pre_call"
      default_on: true
%{ endif ~}

router_settings:
  routing_strategy: usage-based-routing-v2
