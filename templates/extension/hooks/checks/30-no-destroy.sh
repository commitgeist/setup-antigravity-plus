#!/usr/bin/env bash
# 30-no-destroy — GATE (blast radius)
# Regra: comandos destrutivos de alto impacto nunca passam por hook.
# Complementa a guardrails.toml — defesa em profundidade. Alinhado às regras
# invioláveis: proibido kubectl delete/apply direto em prod, terraform
# destroy, git push --force, rm -rf catastrófico.
CHECK_ID="no-destroy"
source "$(dirname "$0")/../lib/common.sh"

cmd="${GEM_COMMAND:-}"
[[ -z "$cmd" ]] && pass

norm="$(echo "$cmd" | tr -s ' ')"

declare -A DANGER=(
  ["rm -rf /"]="remoção recursiva de diretório raiz"
  ["rm -rf /*"]="remoção recursiva de raiz"
  ["rm -rf ~"]="remoção do home"
  ["terraform destroy"]="destruição de infraestrutura Terraform"
  ["kubectl delete namespace"]="deleção de namespace K8s"
  ["kubectl delete ns"]="deleção de namespace K8s"
  ["git push --force"]="force push (reescrita de histórico)"
  ["git push -f"]="force push (reescrita de histórico)"
  ["mkfs"]="formatação de filesystem"
  ["dd if="]="escrita raw em device"
  [":(){ :|& };:"]="fork bomb"
  ["DROP DATABASE"]="drop de banco de dados"
  ["DROP TABLE"]="drop de tabela"
)

for pat in "${!DANGER[@]}"; do
  if [[ "$norm" == *"$pat"* ]]; then
    block "comando destrutivo bloqueado: ${DANGER[$pat]}" \
      "Comando: $cmd" \
      "" \
      "Destrutivos de alto impacto não passam pelo guardrail — nem com" \
      "confirmação. GitOps: mudanças de workload via commit nos repos" \
      "argocd-manifests-*. Se for intencional e seguro, rode manualmente" \
      "fora do agente ou ajuste hooks/registry.json."
  fi
done
pass
