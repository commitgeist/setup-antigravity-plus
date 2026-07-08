#!/usr/bin/env bash
# guardrails.sh — hook BeforeTool do Gemini CLI (runner do harness)
#
# É a peça que torna as regras IMPOSTAS por máquina, não confiança no agente.
# Registrado em hooks/hooks.json da extension via ${extensionPath}.
#
# Contrato do Gemini CLI (docs/hooks/reference.md):
#   • Input:  JSON no stdin  → { tool_name, tool_input:{...}, cwd, ... }
#   • Output: exit 0  = libera (stdout DEVE ser JSON ou vazio)
#             exit 2  = BLOQUEIA a tool; stderr vira o motivo enviado ao agente
#             outro   = warning não-fatal, a tool prossegue
#   • "Silence is mandatory": nada de texto solto no stdout. Só stderr + exit.
#
# Mecanismo: lê registry.json, para cada check habilitado cujo `on` inclui a
# tool chamada, roda checks/NN-*.sh passando contexto por env. Primeiro check
# que falhar bloqueia. Adicionar regra = dropar checks/NN-nome.sh + entrada no
# registry.json. Este arquivo nunca muda.
#
# Identidade: toda ação bloqueada informa "setup-antigravity extension hook"
# para que o usuário saiba que o guardrail veio da extension, não do projeto.
set -uo pipefail

HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REGISTRY="${HOOK_DIR}/registry.json"
CHECKS_DIR="${HOOK_DIR}/checks"
ROOT="${GEMINI_PROJECT_DIR:-${GEMINI_CWD:-$(pwd)}}"

command -v jq >/dev/null 2>&1 || { echo "guardrails: jq ausente, checks pulados" >&2; exit 0; }
[[ -f "$REGISTRY" ]] || exit 0

INPUT="$(cat)"
TOOL="$(jq -r '.tool_name // empty' <<<"$INPUT" 2>/dev/null)"
[[ -z "$TOOL" ]] && exit 0

FILE="$(jq -r '.tool_input.file_path // empty' <<<"$INPUT" 2>/dev/null)"
COMMAND="$(jq -r '.tool_input.command // empty' <<<"$INPUT" 2>/dev/null)"

CONTENT_FILE=""
CONTENT="$(jq -r '.tool_input.content // .tool_input.new_string // empty' <<<"$INPUT" 2>/dev/null)"
if [[ -n "$CONTENT" ]]; then
  CONTENT_FILE="$(mktemp "${TMPDIR:-/tmp}/gemguard.XXXXXX")"
  printf '%s' "$CONTENT" >"$CONTENT_FILE"
fi
cleanup() { [[ -n "$CONTENT_FILE" ]] && rm -f "$CONTENT_FILE"; }
trap cleanup EXIT

export GEM_TOOL="$TOOL" GEM_FILE="$FILE" GEM_COMMAND="$COMMAND" \
       GEM_CONTENT="$CONTENT_FILE" GEM_ROOT="$ROOT"

mapfile -t SCRIPTS < <(
  jq -r --arg tool "$TOOL" '
    .checks
    | map(select(.enabled and (.on | index($tool))))
    | sort_by(.priority)
    | .[].script
  ' "$REGISTRY" 2>/dev/null
)

for script in "${SCRIPTS[@]}"; do
  [[ -z "$script" ]] && continue
  path="${CHECKS_DIR}/${script}"
  [[ -f "$path" ]] || continue
  if ! msg="$(bash "$path" 2>&1)"; then
    echo "$msg" >&2
    exit 2
  fi
done

exit 0
