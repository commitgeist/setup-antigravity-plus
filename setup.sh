#!/usr/bin/env bash
# setup-antigravity-plus — Wizard de setup do Gemini CLI Extension
# Versão: 2.0.0
# Uso:  bash setup.sh [--answers FILE] [-h|--help]
set -euo pipefail

VERSION="2.0.0"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATES_DIR="${SCRIPT_DIR}/templates"
EXTENSION_DIR="${HOME}/.gemini/extensions/setup-antigravity"

if [[ "${BASH_VERSINFO[0]}" -lt 4 ]] || { [[ "${BASH_VERSINFO[0]}" -eq 4 ]] && [[ "${BASH_VERSINFO[1]}" -lt 3 ]]; }; then
  echo "ERRO: Bash 4.3+ necessário (namerefs). Versão atual: ${BASH_VERSION}" >&2
  [[ "$(uname)" == "Darwin" ]] && echo "Dica: brew install bash" >&2
  exit 1
fi
command -v jq >/dev/null 2>&1 || { echo "ERRO: 'jq' é necessário. Instale com: sudo apt install jq / brew install jq" >&2; exit 1; }
[[ -d "${TEMPLATES_DIR}" ]] || { echo "ERRO: Diretório templates/ não encontrado em ${SCRIPT_DIR}" >&2; exit 1; }

if [[ -t 1 ]]; then
  RED='\033[0;31m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'; YELLOW='\033[1;33m'
  BOLD='\033[1m'; DIM='\033[2m'; NC='\033[0m'
else
  RED=''; GREEN=''; CYAN=''; YELLOW=''; BOLD=''; DIM=''; NC=''
fi

info()  { echo -e "${CYAN}[setup]${NC} $*" >&2; }
ok()    { echo -e "${GREEN}[ok]${NC} $*" >&2; }
warn()  { echo -e "${YELLOW}[warn]${NC} $*" >&2; }
err()   { echo -e "${RED}[err]${NC} $*" >&2; }

ANSWERS_FILE=""
NONINTERACTIVE=false

usage() {
  cat >&2 <<EOF
${BOLD}setup-antigravity-plus${NC} v${VERSION}
Wizard de configuração do Gemini CLI para projetos.

Uso:
  bash setup.sh                    # Modo interativo (wizard)
  bash setup.sh --answers FILE     # Modo não-interativo
  bash setup.sh -h | --help        # Ajuda

No Gemini CLI 2.0:
  • Extension instalada em ~/.gemini/extensions/setup-antigravity/
  • Registrada via "gemini extensions link"
  • Hooks, commands, policies, agents, skills via extension
  • GEMINI.md no projeto para convenções

Opções:
  --answers FILE   Arquivo com respostas pré-definidas (shell-sourceable)
  -h, --help       Mostra esta ajuda
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --answers)
      [[ -z "${2:-}" ]] && { err "Faltou o caminho do arquivo após --answers"; exit 1; }
      ANSWERS_FILE="$2"; NONINTERACTIVE=true; shift 2 ;;
    -h|--help)
      usage; exit 0 ;;
    *)
      err "Opção desconhecida: $1"; usage; exit 1 ;;
  esac
done

if [[ "$NONINTERACTIVE" == true ]]; then
  [[ -f "$ANSWERS_FILE" ]] || { err "Arquivo de respostas não encontrado: $ANSWERS_FILE"; exit 1; }
  source "$ANSWERS_FILE"
fi

ask() {
  local var="$1" prompt="$2" default="${3:-}"
  if [[ "$NONINTERACTIVE" == true ]]; then
    if [[ -z "${!var:-}" ]]; then declare -g "$var"="$default"; fi
    return
  fi
  local input
  if [[ -n "$default" ]]; then
    read -r -p "$(echo -e "${CYAN}?${NC} ${prompt} [${DIM}${default}${NC}]: ")" input >&2
    declare -g "$var"="${input:-$default}"
  else
    read -r -p "$(echo -e "${CYAN}?${NC} ${prompt}: ")" input >&2
    declare -g "$var"="$input"
  fi
}

pick() {
  local var="$1" prompt="$2" options_csv="$3"
  IFS=',' read -ra options <<< "$options_csv"
  if [[ "$NONINTERACTIVE" == true ]]; then
    if [[ -z "${!var:-}" ]]; then declare -g "$var"="${options[0]}"; fi
    return
  fi
  echo -e "\n${CYAN}?${NC} ${prompt}" >&2
  local i=1
  for opt in "${options[@]}"; do
    echo -e "  ${BOLD}${i})${NC} ${opt}" >&2
    ((i++))
  done
  local choice
  read -r -p "$(echo -e "${CYAN}→${NC} Escolha [1]: ")" choice >&2
  choice="${choice:-1}"
  if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#options[@]} )); then
    declare -g "$var"="${options[$((choice-1))]}"
  else
    declare -g "$var"="${options[0]}"
  fi
}

multiselect() {
  local var="$1" prompt="$2" options_csv="$3" out_var="$4"
  local -n __ms_out="$out_var"
  IFS=',' read -ra options <<< "$options_csv"

  if [[ "$NONINTERACTIVE" == true ]]; then
    local val="${!var:-}"
    if [[ -n "$val" ]]; then
      IFS=',' read -ra __ms_out <<< "$val"
    else
      __ms_out=("${options[@]}")
    fi
    return
  fi

  echo -e "\n${CYAN}?${NC} ${prompt} ${DIM}(números separados por vírgula)${NC}" >&2
  local i=1
  for opt in "${options[@]}"; do
    echo -e "  ${BOLD}${i})${NC} ${opt}" >&2
    ((i++))
  done
  local choices
  read -r -p "$(echo -e "${CYAN}→${NC} Escolha [todos]: ")" choices >&2
  if [[ -z "$choices" ]]; then
    __ms_out=("${options[@]}")
  else
    __ms_out=()
    IFS=',' read -ra nums <<< "$choices"
    for n in "${nums[@]}"; do
      n="$(echo "$n" | tr -d ' ')"
      if [[ "$n" =~ ^[0-9]+$ ]] && (( n >= 1 && n <= ${#options[@]} )); then
        __ms_out+=("${options[$((n-1))]}")
      fi
    done
  fi
  declare -g "$var"="$(IFS=','; echo "${__ms_out[*]}")"
}

has() { local needle="$1"; shift; for item in "$@"; do [[ "$item" == "$needle" ]] && return 0; done; return 1; }

backup_if_exists() {
  local f="$1"
  if [[ -e "$f" ]]; then
    local bak
    bak="${f}.bak.$(date +%Y%m%d%H%M%S)"
    cp -a "$f" "$bak"
    warn "Backup: ${f} → ${bak}"
  fi
}

install_template() {
  local src="$1" dest="$2"
  local dest_dir; dest_dir="$(dirname "$dest")"
  mkdir -p "$dest_dir"
  backup_if_exists "$dest"
  cp -a "$src" "$dest"
}

# ── WIZARD ─────────────────────────────────────────────────────────────────────
echo -e "\n${BOLD}╔══════════════════════════════════════════════════╗${NC}" >&2
echo -e "${BOLD}║   setup-antigravity-plus v${VERSION}              ║${NC}" >&2
echo -e "${BOLD}║   Configuração do Gemini CLI 2.0                ║${NC}" >&2
echo -e "${BOLD}╚══════════════════════════════════════════════════╝${NC}\n" >&2

# ── Step 1: Escopo ────────────────────────────────────────────────────────────
info "Step 1/12 — Escopo"
pick SCOPE "Escopo do projeto?" "projeto,global"
if [[ "$SCOPE" == "global" ]]; then
  PROJECT_DIR="${HOME}/.gemini"
else
  PROJECT_DIR=".gemini"
fi

info "  Extension: ${EXTENSION_DIR}"
info "  Projeto:   ${PROJECT_DIR} (scope ${SCOPE})"

# ── Step 2: Perfil ────────────────────────────────────────────────────────────
info "Step 2/12 — Perfil"
pick PROFILE "Qual o seu perfil de trabalho?" "devops,appdev,tooling,custom"

# ── Step 3: Stack ─────────────────────────────────────────────────────────────
info "Step 3/12 — Stack"

declare -a CLOUDS_ARR=() LANGUAGES_ARR=() DBS_ARR=()
CICD="${CICD:-}" IAC="${IAC:-}" USE_K8S="${USE_K8S:-}" FRONTEND="${FRONTEND:-}" BACKEND_FRAMEWORK="${BACKEND_FRAMEWORK:-}" USE_DOCKER="${USE_DOCKER:-}" VCS="${VCS:-}"

case "$PROFILE" in
  devops)
    multiselect CLOUDS "Clouds utilizadas" "AWS,Azure,GCP" CLOUDS_ARR
    pick IAC "Ferramenta de IaC" "Terraform,CloudFormation,Pulumi,Nenhum"
    pick USE_K8S "Usa Kubernetes?" "Sim,Não"
    pick CICD "CI/CD" "GitHub Actions,Azure Pipelines,GitLab CI,Nenhum"
    multiselect DBS "Bancos de dados" "PostgreSQL,MySQL,MongoDB,Redis,Nenhum" DBS_ARR
    ;;
  appdev)
    multiselect LANGUAGES "Linguagens" "TypeScript,Python,C#/.NET,Go,Rust,Java" LANGUAGES_ARR
    if has "TypeScript" "${LANGUAGES_ARR[@]:-}"; then
      pick BACKEND_FRAMEWORK "Framework Node.js" "Express,Fastify,NestJS,Hono,Nenhum"
    elif has "Python" "${LANGUAGES_ARR[@]:-}"; then
      pick BACKEND_FRAMEWORK "Framework Python" "FastAPI,Django,Flask,Nenhum"
    elif has "C#/.NET" "${LANGUAGES_ARR[@]:-}"; then
      pick BACKEND_FRAMEWORK "Framework .NET" "Minimal API,ASP.NET MVC,Nenhum"
    elif has "Go" "${LANGUAGES_ARR[@]:-}"; then
      pick BACKEND_FRAMEWORK "Framework Go" "Gin,Echo,Chi,stdlib,Nenhum"
    fi
    pick FRONTEND "Frontend" "React,Next.js,Vue,Angular,Svelte,Nenhum"
    multiselect DBS "Bancos de dados" "PostgreSQL,MySQL,MongoDB,Redis,SQLite,Nenhum" DBS_ARR
    pick USE_DOCKER "Usar Docker?" "Sim,Não"
    pick VCS "Controle de versão" "GitHub,GitLab,Azure DevOps,Bitbucket,Nenhum"
    ;;
  tooling)
    multiselect LANGUAGES "Linguagens" "Python,Go" LANGUAGES_ARR
    multiselect CLOUDS "Cloud APIs" "AWS,Azure,GCP,Nenhum" CLOUDS_ARR
    pick USE_K8S "Interage com Kubernetes?" "Sim,Não"
    pick USE_DOCKER "Usar Docker?" "Sim,Não"
    pick VCS "Controle de versão" "GitHub,GitLab,Azure DevOps,Bitbucket,Nenhum"
    ;;
  custom)
    multiselect CLOUDS "Clouds" "AWS,Azure,GCP,Nenhum" CLOUDS_ARR
    multiselect LANGUAGES "Linguagens" "TypeScript,Python,C#/.NET,Go,Rust,Java" LANGUAGES_ARR
    pick IAC "IaC" "Terraform,CloudFormation,Pulumi,Nenhum"
    pick USE_K8S "Kubernetes?" "Sim,Não"
    pick CICD "CI/CD" "GitHub Actions,Azure Pipelines,GitLab CI,Nenhum"
    pick FRONTEND "Frontend" "React,Next.js,Vue,Angular,Svelte,Nenhum"
    multiselect DBS "Bancos de dados" "PostgreSQL,MySQL,MongoDB,Redis,SQLite,Nenhum" DBS_ARR
    pick USE_DOCKER "Docker?" "Sim,Não"
    pick VCS "VCS" "GitHub,GitLab,Azure DevOps,Bitbucket,Nenhum"
    ;;
esac

# ── Step 4: Autenticação ──────────────────────────────────────────────────────
info "Step 4/12 — Autenticação"
pick AUTH_METHOD "Como autenticar no Gemini?" "api-key,oauth,vertex-ai,skip"

case "$AUTH_METHOD" in
  api-key)
    ask GEMINI_API_KEY "Cole sua API Key do Google AI Studio" ""
    ;;
  vertex-ai)
    ask GCP_PROJECT "ID do projeto GCP" ""
    ask GCP_LOCATION "Região" "us-central1"
    ;;
  oauth|skip) ;;
esac

# ── Step 5: Modelo ────────────────────────────────────────────────────────────
info "Step 5/12 — Modelo"
pick MODEL "Modelo padrão" "gemini-2.5-pro,gemini-2.5-flash,custom"
if [[ "$MODEL" == "custom" ]]; then
  ask MODEL "ID do modelo customizado" ""
fi

# ── Step 6: Agents ────────────────────────────────────────────────────────────
info "Step 6/12 — Agents"

declare -a AGENTS_ARR=()
case "$PROFILE" in
  devops)
    multiselect AGENTS "Agents a instalar" "architect,devops-engineer,reviewer,secops" AGENTS_ARR
    ;;
  appdev|tooling)
    multiselect AGENTS "Agents a instalar" "architect,developer,reviewer,tester,secops" AGENTS_ARR
    ;;
  custom)
    multiselect AGENTS "Agents a instalar" "architect,developer,devops-engineer,reviewer,tester,secops" AGENTS_ARR
    ;;
esac

# ── Step 7: Instalar Extension ────────────────────────────────────────────────
info "Step 7/12 — Instalando extension"

EXTENSION_AGENTS_DIR="${EXTENSION_DIR}/agents"
EXTENSION_SKILLS_DIR="${EXTENSION_DIR}/skills"
EXTENSION_HOOKS_DIR="${EXTENSION_DIR}/hooks"
EXTENSION_COMMANDS_DIR="${EXTENSION_DIR}/commands"
EXTENSION_POLICIES_DIR="${EXTENSION_DIR}/policies"

mkdir -p "${EXTENSION_DIR}" "${EXTENSION_AGENTS_DIR}" "${EXTENSION_SKILLS_DIR}" \
         "${EXTENSION_HOOKS_DIR}/checks" "${EXTENSION_HOOKS_DIR}/lib" \
         "${EXTENSION_COMMANDS_DIR}" "${EXTENSION_POLICIES_DIR}"

# gemini-extension.json
install_template "${TEMPLATES_DIR}/extension/gemini-extension.json" "${EXTENSION_DIR}/gemini-extension.json"
ok "gemini-extension.json"

# Hooks
install_template "${TEMPLATES_DIR}/extension/hooks/hooks.json" "${EXTENSION_HOOKS_DIR}/hooks.json"
install_template "${TEMPLATES_DIR}/extension/hooks/guardrails.sh" "${EXTENSION_HOOKS_DIR}/guardrails.sh"
install_template "${TEMPLATES_DIR}/extension/hooks/registry.json" "${EXTENSION_HOOKS_DIR}/registry.json"
install_template "${TEMPLATES_DIR}/extension/hooks/README.md" "${EXTENSION_HOOKS_DIR}/README.md"
install_template "${TEMPLATES_DIR}/extension/hooks/lib/common.sh" "${EXTENSION_HOOKS_DIR}/lib/common.sh"
for check in "${TEMPLATES_DIR}/extension/hooks/checks/"*.sh; do
  [[ -f "$check" ]] || continue
  install_template "$check" "${EXTENSION_HOOKS_DIR}/checks/$(basename "$check")"
done
chmod +x "${EXTENSION_HOOKS_DIR}/guardrails.sh"
find "${EXTENSION_HOOKS_DIR}/checks" -name '*.sh' -exec chmod +x {} +
ok "hooks/ (guardrails.sh + 3 checks)"

# Commands
for cmd_tpl in "${TEMPLATES_DIR}/extension/commands/"*.toml; do
  [[ -e "$cmd_tpl" ]] || continue
  install_template "$cmd_tpl" "${EXTENSION_COMMANDS_DIR}/$(basename "$cmd_tpl")"
done
ok "commands/ (adr, validate, review, secaudit, harness)"

# Policies
install_template "${TEMPLATES_DIR}/extension/policies/guardrails.toml" "${EXTENSION_POLICIES_DIR}/guardrails.toml"
ok "policies/ (guardrails.toml)"

# Agents
for agent in "${AGENTS_ARR[@]}"; do
  local_tpl="${TEMPLATES_DIR}/extension/agents/${agent}.md.tpl"
  if [[ -f "$local_tpl" ]]; then
    dest="${EXTENSION_AGENTS_DIR}/${agent}.md"
    install_template "$local_tpl" "$dest"
    sed -i "s/{{MODEL}}/${MODEL}/g" "$dest"
    ok "Agent: ${agent} (model: ${MODEL})"
  else
    warn "Template não encontrado: ${agent}.md.tpl"
  fi
done

# Skills
install_skill() {
  local name="$1"
  local src="${TEMPLATES_DIR}/extension/skills/${name}"
  if [[ -d "$src" ]]; then
    local dest="${EXTENSION_SKILLS_DIR}/${name}"
    mkdir -p "$dest"
    cp -a "$src/." "$dest/"
    INSTALLED_SKILLS+=("$name")
    ok "Skill: ${name}"
  else
    warn "Skill não encontrada: ${name}"
  fi
}

INSTALLED_SKILLS=()

has "AWS"              "${CLOUDS_ARR[@]:-}" && install_skill "aws-infra"
[[ "${IAC:-}" == "Terraform" ]]             && install_skill "terraform"
[[ "${USE_K8S:-}" == "Sim" ]]               && install_skill "kubernetes"
[[ "${USE_K8S:-}" == "Sim" ]]               && install_skill "helm"
[[ "${USE_K8S:-}" == "Sim" ]]               && install_skill "gitops-argocd"
[[ "$PROFILE" == "devops" ]]                && install_skill "observability"
[[ "${CICD:-}" == "Azure Pipelines" ]]      && install_skill "azure-pipelines"
has "PostgreSQL"       "${DBS_ARR[@]:-}"    && install_skill "postgres"

has "TypeScript"       "${LANGUAGES_ARR[@]:-}" && install_skill "typescript"
has "Python"           "${LANGUAGES_ARR[@]:-}" && install_skill "python"
has "C#/.NET"          "${LANGUAGES_ARR[@]:-}" && install_skill "dotnet"
has "Go"               "${LANGUAGES_ARR[@]:-}" && install_skill "golang"
[[ "${FRONTEND:-}" == "React" ]]               && install_skill "react"
[[ "${FRONTEND:-}" == "Next.js" ]]             && install_skill "nextjs"

[[ "${USE_DOCKER:-}" == "Sim" ]] && install_skill "docker"

install_skill "testing"
install_skill "git-workflow"

# ── Step 8: Link extension ─────────────────────────────────────────────────────
info "Step 8/12 — Vinculando extension"

if command -v gemini >/dev/null 2>&1; then
  if gemini extensions link "$EXTENSION_DIR" 2>&1; then
    ok "Extension registrada: gemini extensions link ${EXTENSION_DIR}"
  else
    warn "Falha ao linkar extension. Tente manualmente: gemini extensions link ${EXTENSION_DIR}"
  fi
else
  warn "CLI 'gemini' não encontrado. Para ativar a extension, execute:"
  warn "  gemini extensions link ${EXTENSION_DIR}"
fi

# ── Step 9: MCP Global ─────────────────────────────────────────────────────────
info "Step 9/12 — Configurando MCP global"

MCP_CONFIG="${HOME}/.gemini/config/mcp_config.json"
mkdir -p "$(dirname "$MCP_CONFIG")"
backup_if_exists "$MCP_CONFIG"

if [[ -f "$MCP_CONFIG" ]] && jq empty "$MCP_CONFIG" 2>/dev/null; then
  mcp_cfg="$(cat "$MCP_CONFIG")"
else
  mcp_cfg='{}'
fi

if ! jq 'has("mcpServers")' <<< "$mcp_cfg" | grep -q true; then
  mcp_cfg="$(jq '. + {mcpServers: {}}' <<< "$mcp_cfg")"
fi

if [[ "${VCS:-}" == "GitHub" ]]; then
  mcp_cfg="$(jq '.mcpServers.github = {
    "command": "npx",
    "args": ["-y", "@modelcontextprotocol/server-github"],
    "env": {"GITHUB_TOKEN": "$GITHUB_TOKEN"}
  }' <<< "$mcp_cfg")"
fi

if [[ "${USE_K8S:-}" == "Sim" ]]; then
  mcp_cfg="$(jq '.mcpServers.kubernetes = {
    "command": "npx",
    "args": ["-y", "kubernetes-mcp-server@latest"],
    "disabled": true
  }' <<< "$mcp_cfg")"
fi

mcp_cfg="$(jq '.mcpServers.context7 = {
  "command": "npx",
  "args": ["-y", "@upstash/context7-mcp@latest"]
}' <<< "$mcp_cfg")"

echo "$mcp_cfg" | jq '.' > "$MCP_CONFIG"
if jq empty "$MCP_CONFIG" 2>/dev/null; then
  ok "MCP global: ${MCP_CONFIG}"
else
  err "MCP config com JSON inválido!"; exit 1
fi

# ── Step 10: Config do projeto ──────────────────────────────────────────────────
info "Step 10/12 — Configurando projeto"

PROJECT_SETTINGS="${PROJECT_DIR}/settings.json"
mkdir -p "$(dirname "$PROJECT_SETTINGS")"
backup_if_exists "$PROJECT_SETTINGS"

cfg='{"$schema":"https://raw.githubusercontent.com/google-gemini/gemini-cli/main/schemas/settings.schema.json"}'

if [[ -n "${MODEL:-}" ]]; then
  cfg="$(jq --arg m "$MODEL" '. + {selectedModel: $m}' <<< "$cfg")"
fi

echo "$cfg" | jq '.' > "$PROJECT_SETTINGS"
if jq empty "$PROJECT_SETTINGS" 2>/dev/null; then
  ok "settings.json: ${PROJECT_SETTINGS}"
else
  err "settings.json com JSON inválido!"; exit 1
fi

case "${AUTH_METHOD:-skip}" in
  api-key)
    if [[ -n "${GEMINI_API_KEY:-}" ]]; then
      local_env="${PROJECT_DIR}/.env"
      backup_if_exists "$local_env"
      echo "GEMINI_API_KEY=${GEMINI_API_KEY}" > "$local_env"
      ok "API Key salva em ${local_env}"
    fi
    ;;
  vertex-ai)
    local_env="${PROJECT_DIR}/.env"
    backup_if_exists "$local_env"
    cat > "$local_env" <<ENVEOF
GOOGLE_CLOUD_PROJECT=${GCP_PROJECT:-}
GOOGLE_CLOUD_LOCATION=${GCP_LOCATION:-us-central1}
GOOGLE_GENAI_USE_VERTEXAI=True
ENVEOF
    ok "Vertex AI config salva em ${local_env}"
    ;;
esac

# ── Step 11: GEMINI.md ─────────────────────────────────────────────────────────
info "Step 11/12 — Gerando GEMINI.md"

if [[ "$SCOPE" == "global" ]]; then
  GEMINI_MD="${HOME}/.gemini/GEMINI.md"
else
  GEMINI_MD="GEMINI.md"
fi
backup_if_exists "$GEMINI_MD"

gen_agents_table() {
  for agent in "${AGENTS_ARR[@]}"; do
    case "$agent" in
      architect)       echo "| \`@architect\` | Planeja e projeta soluções. Gera ADRs. NUNCA implementa. |" ;;
      developer)       echo "| \`@developer\` | Implementa features, APIs e serviços. |" ;;
      devops-engineer) echo "| \`@devops-engineer\` | Gerencia infra, CI/CD e deploys. |" ;;
      reviewer)        echo "| \`@reviewer\` | Revisa código (read-only). Roda linters e testes. |" ;;
      tester)          echo "| \`@tester\` | Escreve apenas arquivos de teste. |" ;;
      secops)          echo "| \`@secops\` | Auditor de segurança (read-only). Reporta, nunca corrige. |" ;;
    esac
  done
}

gen_skills_list() {
  for skill in "${INSTALLED_SKILLS[@]}"; do
    echo "- \`${skill}\`"
  done
}

{
  echo "# Configuração do Projeto — Gemini CLI"
  echo ""
  echo "> Gerado por setup-antigravity-plus v${VERSION}"
  echo ""
  echo "## Stack"
  echo "- **Perfil**: ${PROFILE}"
  [[ -n "${CLOUDS:-}" ]]      && echo "- **Clouds**: ${CLOUDS}"
  [[ -n "${LANGUAGES:-}" ]]   && echo "- **Linguagens**: ${LANGUAGES}"
  [[ -n "${IAC:-}" && "${IAC}" != "Nenhum" ]]        && echo "- **IaC**: ${IAC}"
  [[ -n "${USE_K8S:-}" ]]     && echo "- **K8s**: ${USE_K8S}"
  [[ -n "${CICD:-}" && "${CICD}" != "Nenhum" ]]      && echo "- **CI/CD**: ${CICD}"
  [[ -n "${DBS:-}" ]]         && echo "- **Bancos**: ${DBS}"
  [[ -n "${USE_DOCKER:-}" ]]  && echo "- **Docker**: ${USE_DOCKER}"
  [[ -n "${VCS:-}" && "${VCS}" != "Nenhum" ]]        && echo "- **VCS**: ${VCS}"
  echo ""
  echo "## Agents"
  gen_agents_table
  echo ""
  echo "## Skills"
  gen_skills_list
  echo ""
  echo "## Identidade dos Agents"
  echo "Cada agente se identifica no início da resposta:"
  echo "- **@architect** → \"**@architect** atuando\""
  echo "- **@developer** → \"**@developer** atuando\""
  echo "- **@devops-engineer** → \"**@devops-engineer** atuando\""
  echo "- **@reviewer** → \"**@reviewer** atuando\""
  echo "- **@secops** → \"**@secops** atuando\""
  echo "- **@tester** → \"**@tester** atuando\""
  echo "Se você não vir essa identidade, o setup pode não ter carregado corretamente."
  echo ""
  echo "## Guardrails"
  echo "Três camadas de defesa em profundidade via extension:"
  echo "- **excludeTools** (manifest): terraform destroy, kubectl delete ns, rm -rf /, git push --force"
  echo "- **Hooks BeforeTool** (hooks/guardrails.sh): no-secrets, no-destroy, protect-env"
  echo "- **Policies** (policies/guardrails.toml): deny declarativo — funcionam em extension"
  echo ""
  echo "## Modelo"
  echo "- **Modelo padrão**: \`${MODEL}\`"
} > "$GEMINI_MD"

ok "GEMINI.md gerado em ${GEMINI_MD}"

# ── Step 12: Resumo ────────────────────────────────────────────────────────────
info "Step 12/12 — Resumo"

echo "" >&2
MISSING_DEPS=()
command -v npx  >/dev/null 2>&1 || MISSING_DEPS+=("npx (Node.js)")
command -v gemini >/dev/null 2>&1 || MISSING_DEPS+=("gemini CLI")
command -v docker >/dev/null 2>&1 || MISSING_DEPS+=("docker")

if [[ ${#MISSING_DEPS[@]} -gt 0 ]]; then
  warn "Dependências opcionais não encontradas:"
  for dep in "${MISSING_DEPS[@]}"; do
    echo -e "  ${YELLOW}•${NC} ${dep}" >&2
  done
  echo "" >&2
fi

echo -e "${BOLD}╔══════════════════════════════════════════════════╗${NC}" >&2
echo -e "${BOLD}║   ✅ Setup concluído com sucesso!                ║${NC}" >&2
echo -e "${BOLD}╚══════════════════════════════════════════════════╝${NC}" >&2
echo "" >&2
echo -e "  ${BOLD}Extension:${NC}  ${EXTENSION_DIR}" >&2
echo -e "  ${BOLD}MCP:${NC}        ${MCP_CONFIG}" >&2
echo -e "  ${BOLD}Projeto:${NC}    ${PROJECT_DIR} (scope: ${SCOPE})" >&2
echo -e "  ${BOLD}Perfil:${NC}     ${PROFILE}" >&2
echo -e "  ${BOLD}Modelo:${NC}     ${MODEL}" >&2
echo -e "  ${BOLD}Agents:${NC}     ${AGENTS}" >&2
echo -e "  ${BOLD}Skills:${NC}     $(IFS=','; echo "${INSTALLED_SKILLS[*]}")" >&2
echo -e "  ${BOLD}Guardrails:${NC} hooks + policies + excludeTools" >&2
echo -e "  ${BOLD}Commands:${NC}   /adr /validate /review /secaudit /harness" >&2
echo -e "  ${BOLD}Config:${NC}     ${PROJECT_SETTINGS}" >&2
echo -e "  ${BOLD}Regras:${NC}     ${GEMINI_MD}" >&2
echo "" >&2
echo -e "  ${CYAN}Próximo passo:${NC} Execute ${BOLD}gemini${NC} no diretório do projeto." >&2
echo -e "  ${CYAN}Reinicie a sessão${NC} para que a extension seja carregada." >&2
echo "" >&2
