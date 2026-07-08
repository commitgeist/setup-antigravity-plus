#!/usr/bin/env bash
# hooks/lib/common.sh — helpers compartilhados pelos checks do guardrail
#
# Todo check em hooks/checks/*.sh dá `source` neste arquivo. O contexto chega
# por variáveis de ambiente, exportadas pelo guardrails.sh:
#
#   GEM_TOOL      nome da tool (write_file|replace|run_shell_command)
#   GEM_FILE      caminho do arquivo alvo (write_file/replace)
#   GEM_COMMAND   comando shell (run_shell_command)
#   GEM_CONTENT   caminho de arquivo temp com o conteúdo a escrever
#   GEM_ROOT      raiz do projeto
#
# Contrato de saída de um check:
#   exit 0   → PASSOU (libera)
#   exit !=0 → BLOQUEIA. Escreva no stdout/stderr a mensagem que o agente vê.
set -uo pipefail

GEM_TOOL="${GEM_TOOL:-}"
GEM_FILE="${GEM_FILE:-}"
GEM_COMMAND="${GEM_COMMAND:-}"
GEM_CONTENT="${GEM_CONTENT:-}"
GEM_ROOT="${GEM_ROOT:-$(pwd)}"

is_test_file() {
  local f="$1"
  [[ "$f" =~ \.(test|spec)\. ]] && return 0
  [[ "$f" =~ /(tests?|__tests__|spec|fixtures|mocks)/ ]] && return 0
  [[ "$f" =~ /test_[^/]+\.py$ ]] && return 0
  return 1
}

is_docs_file() {
  local f="$1"
  [[ "$f" =~ /(docs)/ ]] && return 0
  [[ "$f" =~ \.(md|adr)$ ]] && return 0
  return 1
}

is_env_file() {
  local f
  f="$(basename "$1")"
  [[ "$f" =~ ^\.env($|\.) ]] || return 1
  [[ "$f" =~ \.(example|sample|template|dist)$ ]] && return 1
  return 0
}

block() {
  echo "⛔ setup-antigravity [${CHECK_ID:-check}]: $1"
  shift || true
  local line
  for line in "$@"; do echo "   $line"; done
  exit 1
}

pass() { exit 0; }
