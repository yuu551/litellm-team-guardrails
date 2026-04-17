# Team Bedrock Guardrail Plugin

LiteLLM OSS 向けのカスタムガードレールプラグインです。
チームの metadata に応じて異なる Bedrock Guardrail を自動適用します。
LiteLLM のフォークは不要で、公式イメージにそのまま載せられます。

## 仕組み

リクエストが来ると、LiteLLM が Virtual Key からチーム情報を解決し、プラグインの `async_pre_call_hook` に渡します。
プラグインはチームの metadata を読み取り、対応する Bedrock Guardrail を `ApplyGuardrail` API で適用します。

```
リクエスト → LiteLLM (team_id 解決) → プラグイン → Bedrock ApplyGuardrail → BLOCK or PASS
```

## ガードレールの解決順序（重ねがけ）

1. **BASE_GUARDRAIL_LEVEL** — 全チーム共通のベースライン
2. **Team metadata** — チーム固有の設定（以下のいずれか、または両方）
   - `guardrail_level`: 名前付きレベル（GUARDRAIL_LEVELS から解決）
   - `guardrail_id` + `guardrail_version`: Bedrock Guardrail ID の直接指定

すべてのレイヤーが順番に適用され、どれか1つでもブロックしたらリクエストは拒否されます。

## 環境変数

| 変数 | 必須 | 説明 | 例 |
|------|:---:|------|-----|
| `GUARDRAIL_LEVELS` | Yes | レベル名 → ガードレール設定の JSON マッピング | `{"standard":[{"guardrailIdentifier":"xxx","guardrailVersion":"1"}],"strict":[{"guardrailIdentifier":"yyy","guardrailVersion":"1"}]}` |
| `BASE_GUARDRAIL_LEVEL` | No | 全チームに適用されるデフォルトレベル名 | `standard` |
| `AWS_REGION` | No | Bedrock Runtime のリージョン（デフォルト: `us-east-1`） | `us-east-1` |

## チーム metadata の設定

LiteLLM Admin UI または API でチームの metadata を設定します。

### パターン 1: 名前付きレベル

```json
{"guardrail_level": "strict"}
```

`GUARDRAIL_LEVELS` に定義されたレベルを指定します。ベースラインの上に重ねがけされます。

### パターン 2: Bedrock Guardrail ID 直接指定

```json
{"guardrail_id": "abc123def", "guardrail_version": "1"}
```

Terraform/CFn 管理外のガードレールを直接指定できます。`guardrail_version` を省略すると `DRAFT` が使われます。

### パターン 3: 両方指定（3重の重ねがけ）

```json
{"guardrail_level": "strict", "guardrail_id": "abc123def", "guardrail_version": "1"}
```

ベース → named level → direct ID の順に全て適用されます。

### パターン 4: 未設定

```json
{}
```

`BASE_GUARDRAIL_LEVEL` のみが適用されます。`BASE_GUARDRAIL_LEVEL` も未設定の場合、ガードレールなしで通過します。

## 設定例

### API でチーム作成

```shell
# strict レベルのチーム
curl -s "$PROXY/team/new" \
  -H "Authorization: Bearer $MASTER_KEY" \
  -H "Content-Type: application/json" \
  -d '{"team_alias": "finance", "metadata": {"guardrail_level": "strict"}}'

# Bedrock Guardrail ID を直接指定するチーム
curl -s "$PROXY/team/new" \
  -H "Authorization: Bearer $MASTER_KEY" \
  -H "Content-Type: application/json" \
  -d '{"team_alias": "research", "metadata": {"guardrail_id": "abc123def", "guardrail_version": "1"}}'

# ベースラインのみのチーム（metadata 未設定）
curl -s "$PROXY/team/new" \
  -H "Authorization: Bearer $MASTER_KEY" \
  -H "Content-Type: application/json" \
  -d '{"team_alias": "general"}'
```

### チームのレベル変更

```shell
curl -s "$PROXY/team/update" \
  -H "Authorization: Bearer $MASTER_KEY" \
  -H "Content-Type: application/json" \
  -d '{"team_id": "<team-id>", "metadata": {"guardrail_level": "strict"}}'
```

Terraform の変更やデプロイは不要です。

## デプロイ

### ローカル（docker-compose）

```yaml
volumes:
  - ./custom_guardrail/team_guardrail.py:/app/team_guardrail.py
environment:
  - GUARDRAIL_LEVELS={"standard":[{"guardrailIdentifier":"xxx","guardrailVersion":"1"}]}
  - BASE_GUARDRAIL_LEVEL=standard
```

### 本番（ECS Fargate）

Terraform が S3 にプラグインをアップロードし、コンテナ起動時にダウンロードします。
`GUARDRAIL_LEVELS` と `BASE_GUARDRAIL_LEVEL` は ECS タスク定義の環境変数として設定されます。

詳細は `terraform/modules/ecs/main.tf` を参照してください。

## config.yaml

```yaml
guardrails:
  - guardrail_name: "team-guardrail"
    litellm_params:
      guardrail: team_guardrail.TeamBedrockGuardrail
      mode: "pre_call"
      default_on: true
```

`default_on: true` により全リクエストで自動実行されます。
