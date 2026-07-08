#!/usr/bin/env bats
# Testes do setup-antigravity-plus — rode com: bats tests/

REPO_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"

setup() {
  TMP="$(mktemp -d)"
  cd "$TMP"
}

teardown() {
  rm -rf "$TMP"
}

run_setup() {
  run bash "$REPO_DIR/setup.sh" --answers "$REPO_DIR/tests/fixtures/answers.env"
}

@test "setup roda sem erro em modo não-interativo" {
  run_setup
  [ "$status" -eq 0 ]
}

# ── Extension ───────────────────────────────────────────────────────────────────

@test "gemini-extension.json instalado no diretório da extension" {
  run_setup
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/gemini-extension.json" ]
  run jq empty "${HOME}/.gemini/extensions/setup-antigravity/gemini-extension.json"
  [ "$status" -eq 0 ]
}

@test "gemini-extension.json contém excludeTools e mcpServers" {
  run_setup
  run jq 'has("excludeTools")' "${HOME}/.gemini/extensions/setup-antigravity/gemini-extension.json"
  [ "$output" = "true" ]
  run jq 'has("mcpServers")' "${HOME}/.gemini/extensions/setup-antigravity/gemini-extension.json"
  [ "$output" = "true" ]
}

@test "hooks/hooks.json instalado com schema correto (command-based)" {
  run_setup
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/hooks/hooks.json" ]
  run jq empty "${HOME}/.gemini/extensions/setup-antigravity/hooks/hooks.json"
  [ "$status" -eq 0 ]
  run jq -r '.hooks.BeforeTool[0].hooks[0].type' "${HOME}/.gemini/extensions/setup-antigravity/hooks/hooks.json"
  [ "$output" = "command" ]
  run jq -r '.hooks.BeforeTool[0].hooks[0].command' "${HOME}/.gemini/extensions/setup-antigravity/hooks/hooks.json"
  [[ "$output" == *'${extensionPath}'* ]]
}

@test "guardrails.sh instalado e executável" {
  run_setup
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/hooks/guardrails.sh" ]
  [ -x "${HOME}/.gemini/extensions/setup-antigravity/hooks/guardrails.sh" ]
}

@test "registry.json instalado" {
  run_setup
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/hooks/registry.json" ]
  run jq '.checks | length' "${HOME}/.gemini/extensions/setup-antigravity/hooks/registry.json"
  [ "$output" -eq 3 ]
}

@test "checks instalados (protect-env, no-destroy, no-secrets)" {
  run_setup
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/hooks/checks/20-protect-env.sh" ]
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/hooks/checks/30-no-destroy.sh" ]
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/hooks/checks/40-no-secrets.sh" ]
}

@test "lib/common.sh instalado" {
  run_setup
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/hooks/lib/common.sh" ]
}

# ── Commands ───────────────────────────────────────────────────────────────────

@test "5 commands instalados na extension" {
  run_setup
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/commands/adr.toml" ]
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/commands/validate.toml" ]
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/commands/review.toml" ]
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/commands/secaudit.toml" ]
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/commands/harness.toml" ]
  for cmd in adr validate review secaudit harness; do
    run bash -c "head -1 '${HOME}/.gemini/extensions/setup-antigravity/commands/${cmd}.toml' | grep -q '^description ='"
    [ "$status" -eq 0 ]
  done
}

# ── Policies ───────────────────────────────────────────────────────────────────

@test "guardrails.toml instalado na extension" {
  run_setup
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/policies/guardrails.toml" ]
  grep -q "deny" "${HOME}/.gemini/extensions/setup-antigravity/policies/guardrails.toml"
}

# ── Agents ──────────────────────────────────────────────────────────────────────

@test "agents instalados na extension com modelo substituído" {
  run_setup
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/agents/architect.md" ]
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/agents/devops-engineer.md" ]
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/agents/reviewer.md" ]
  [ -f "${HOME}/.gemini/extensions/setup-antigravity/agents/secops.md" ]
  grep -q "model: gemini-2.5-pro" "${HOME}/.gemini/extensions/setup-antigravity/agents/architect.md"
  ! grep -q "{{MODEL}}" "${HOME}/.gemini/extensions/setup-antigravity/agents/architect.md"
}

@test "agents no formato subagent (name + description + tools)" {
  run_setup
  grep -q "^name: architect" "${HOME}/.gemini/extensions/setup-antigravity/agents/architect.md"
  grep -q "^description:" "${HOME}/.gemini/extensions/setup-antigravity/agents/architect.md"
  grep -q "^tools:" "${HOME}/.gemini/extensions/setup-antigravity/agents/architect.md"
}

@test "architect sem run_shell_command (tool whitelist)" {
  run_setup
  ! grep -qE "^\s*-\s*run_shell_command\s*$" "${HOME}/.gemini/extensions/setup-antigravity/agents/architect.md"
}

@test "reviewer sem write_file/replace (read-only)" {
  run_setup
  ! grep -qE "^\s*-\s*(write_file|replace)\s*$" "${HOME}/.gemini/extensions/setup-antigravity/agents/reviewer.md"
}

# ── Skills ──────────────────────────────────────────────────────────────────────

@test "skills condicionais pela stack (devops)" {
  run_setup
  [ -d "${HOME}/.gemini/extensions/setup-antigravity/skills/terraform" ]
  [ -d "${HOME}/.gemini/extensions/setup-antigravity/skills/kubernetes" ]
  [ -d "${HOME}/.gemini/extensions/setup-antigravity/skills/azure-pipelines" ]
  [ -d "${HOME}/.gemini/extensions/setup-antigravity/skills/postgres" ]
}

@test "skills devops instaladas (helm, observability, gitops-argocd)" {
  run_setup
  [ -d "${HOME}/.gemini/extensions/setup-antigravity/skills/helm" ]
  [ -d "${HOME}/.gemini/extensions/setup-antigravity/skills/observability" ]
  [ -d "${HOME}/.gemini/extensions/setup-antigravity/skills/gitops-argocd" ]
}

@test "skills universais sempre instaladas" {
  run_setup
  [ -d "${HOME}/.gemini/extensions/setup-antigravity/skills/testing" ]
  [ -d "${HOME}/.gemini/extensions/setup-antigravity/skills/git-workflow" ]
}

# ── MCP Global ──────────────────────────────────────────────────────────────────

@test "MCP global config gerado e válido" {
  run_setup
  [ -f "${HOME}/.gemini/config/mcp_config.json" ]
  run jq empty "${HOME}/.gemini/config/mcp_config.json"
  [ "$status" -eq 0 ]
  run jq -r '.mcpServers.context7.command' "${HOME}/.gemini/config/mcp_config.json"
  [ "$output" = "npx" ]
}

# ── Projeto ─────────────────────────────────────────────────────────────────────

@test "settings.json do projeto gerado" {
  run_setup
  [ -f ".gemini/settings.json" ]
  run jq empty .gemini/settings.json
  [ "$status" -eq 0 ]
  run jq -r '.selectedModel' .gemini/settings.json
  [ "$output" = "gemini-2.5-pro" ]
}

@test "settings.json NÃO contém hooks nem mcpServers (extension cuida)" {
  run_setup
  run jq 'has("hooks")' .gemini/settings.json
  [ "$output" = "false" ]
  run jq 'has("mcpServers")' .gemini/settings.json
  [ "$output" = "false" ]
}

@test "GEMINI.md gerado no projeto" {
  run_setup
  [ -f "GEMINI.md" ]
  grep -q "devops" GEMINI.md
}

# ── Idempotência ───────────────────────────────────────────────────────────────

@test "idempotência: segunda execução preserva backup" {
  run_setup
  [ "$status" -eq 0 ]
  sleep 1
  run_setup
  [ "$status" -eq 0 ]
  ls "${HOME}/.gemini/config/mcp_config.json.bak."* >/dev/null 2>&1 || \
    ls "GEMINI.md.bak."* >/dev/null 2>&1
}

# ── Help ────────────────────────────────────────────────────────────────────────

@test "--help funciona" {
  run bash "$REPO_DIR/setup.sh" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"setup-antigravity-plus"* ]] || [[ "$output" == *"Uso"* ]]
}
