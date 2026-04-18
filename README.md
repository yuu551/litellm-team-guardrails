# LiteLLM Proxy on AWS (Terraform)

Terraform で構築するシンプルな LiteLLM Proxy 環境です。
ECS Fargate + ALB + RDS（optional）の最小構成で、Amazon Bedrock の Claude モデルを OpenAI 互換 API として公開します。

## Architecture

```
Client (Strands Agents etc.)
    │  OpenAI compatible API (Virtual Key)
    ▼
ALB → ECS Fargate (LiteLLM Proxy)
           │
           ├── Custom Guardrail Plugin → Bedrock Guardrails (per-team)
           ├── Amazon Bedrock (Claude Sonnet / Haiku)
           └── RDS PostgreSQL (optional: Team / Key management)
```

## Prerequisites

- Terraform >= 1.10
- AWS CLI configured
- Amazon Bedrock で使用するモデルが有効化済み

## Quick Start

```shell
cd terraform
cp terraform.tfvars.example terraform.tfvars
# terraform.tfvars を編集
terraform init
terraform apply
```

## Terraform Modules

| Module / Directory | Description |
|--------|------------|
| `terraform/modules/network` | VPC, public/private subnets, NAT Gateway |
| `terraform/modules/ecs` | ECS Fargate, ALB, IAM, S3 (config), Security Groups |
| `terraform/modules/rds` | (optional) PostgreSQL 15 — Team / Virtual Key / Usage tracking |
| `terraform/modules/redis` | (optional) ElastiCache Redis 7.1 — Caching |
| `terraform/modules/guardrail` | (optional) Bedrock Guardrails (multiple levels via `for_each`) |
| `custom_guardrail/` | Team-based guardrail plugin (metadata-driven, no LiteLLM fork) |

## Configuration

`enable_rds` / `enable_redis` / `enable_guardrail` で各コンポーネントを切り替え可能です。
詳細は `terraform.tfvars.example` を参照してください。

## Team Guardrails (Custom Plugin)

`custom_guardrail/` に、チーム単位で Bedrock Guardrails を自動適用するカスタムプラグインがあります。
LiteLLM のフォークや Enterprise ライセンスは不要です。

### 概要

- チームの metadata（`guardrail_level` または `guardrail_id`）に応じて異なるガードレールを適用
- ベースラインガードレール + チーム固有ガードレールの重ねがけに対応
- チーム管理は LiteLLM Admin UI で完結（Terraform の変更不要）

### 管理者の操作

チーム作成時に Admin UI で metadata を設定するだけです。

```
Admin UI → Teams → Create New Team
  → metadata: {"guardrail_level": "strict"}
```

Terraform 管理外の Bedrock Guardrail を直接指定することもできます。

```
metadata: {"guardrail_id": "abc123def", "guardrail_version": "1"}
```

詳細は [`custom_guardrail/README.md`](custom_guardrail/README.md) を参照してください。

## Strands Agents Sample

`strands-sample/` に LiteLLM Proxy 経由で Bedrock Claude を呼び出す Strands Agents のサンプルコードがあります。

```shell
cd strands-sample
uv sync
uv run python main.py claude-haiku
```

## Reference

- [AWS Solutions: Multi-Provider Generative AI Gateway](https://aws.amazon.com/jp/solutions/guidance/multi-provider-generative-ai-gateway-on-aws/)
- [LiteLLM Proxy Docs](https://docs.litellm.ai/docs/simple_proxy)
- [Strands Agents - LiteLLM Provider](https://strandsagents.com/latest/documentation/docs/user-guide/concepts/model-providers/litellm/)
