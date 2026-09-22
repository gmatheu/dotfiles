# omo.jsonc Agent Model Configuration Fix

**Date:** 20260916_1855
**Feature:** Fix oh-my-openagent doctor errors by correcting agent model configuration format in omo.jsonc

## Request

Fix `bunx oh-my-openagent doctor` errors. Reference docs: https://github.com/code-yeongyu/oh-my-openagent/blob/dev/docs/reference/configuration.md

### Clarifications

- User wants to avoid `claude-opus-5` and `gpt-5.6-luna-fast` in their setup since those are pay-as-you-go (not included in opencode-go plan)
- User questioned the meaning of "built-in provider fallback chains handle model selection" — wanted to understand the actual mechanism

## Implementation

The `[opencode].agents` block in `~/.omo/omo.jsonc` only supports `model` (singular string), not `models` (array) or `fallback_models` (deprecated array). The `models` array format works in Senpi/Codex harnesses but not in the OpenCode plugin.

**Changes made:**
- Removed `models` arrays from all agent configurations in `~/.omo/omo.jsonc`
- Kept only `model` (singular) for each agent, with `reasoning` field where applicable
- All agents now use `opencode-go/*` or `xiaomi-token-plan-sgp/*` models (included in plan)

**Final agent model assignments:**

| Agent | Model |
|-------|-------|
| sisyphus | `xiaomi-token-plan-sgp/mimo-v2.5` |
| hephaestus | `opencode-go/kimi-k2.7` |
| oracle | `opencode-go/glm-5.2` |
| librarian | `opencode-go/glm-5.2` |
| explore | `opencode-go/minimax-m2.7` |
| prometheus | `opencode-go/kimi-k2.7` |
| metis | `opencode-go/kimi-k2.7` |
| momus | `opencode-go/glm-5.2` |
| atlas | `opencode-go/glm-5.2` |
| sisyphus-junior | `opencode-go/kimi-k2.6` |

## Design Decisions

- **`model` (singular) only**: The OpenCode plugin schema only supports a single `model` string per agent. Custom fallback chains via config are not supported.
- **Hardcoded fallback chains are system-controlled**: Each agent has a hardcoded fallback chain (e.g., Sisyphus: `anthropic|github-copilot|opencode/claude-opus-5 (max)` → ...). These cannot be overridden via `[opencode]` config.
- **Fallback risk accepted**: If a primary `opencode-go/*` model fails (rate limit, outage), the system falls back through the hardcoded chain, which may include `claude-opus-5` or `gpt-5.6-luna-fast`. No config-level mitigation exists. The user accepted this risk since fallback only triggers on primary model failure.
- **`reasoning` field preserved**: Some agents (e.g., sisyphus) have `reasoning: true` which remains alongside the singular `model`.

## Testing

- Run `bunx oh-my-openagent doctor` — should pass without configuration errors
- Run `bunx oh-my-openagent doctor --verbose` to verify effective model resolution per agent
- Monitor usage to confirm no unexpected pay-as-you-go charges from fallback triggers
