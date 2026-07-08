#!/usr/bin/env bash
# 20-protect-env — GATE (segurança)
# Regra: nunca escrever/editar arquivos .env versionáveis. Secrets vão para
# Key Vault / Variable Groups. .env.example e afins são permitidos.
CHECK_ID="protect-env"
source "$(dirname "$0")/../lib/common.sh"

f="${GEM_FILE:-}"
[[ -z "$f" ]] && pass

if is_env_file "$f"; then
  block "escrita em arquivo .env bloqueada" \
    "Arquivo: $f" \
    "" \
    ".env nunca é commitado (já em .gitignore). Documente variáveis em" \
    ".env.example (sem valores reais) e use Key Vault / Variable Groups" \
    "para os segredos de verdade."
fi
pass
