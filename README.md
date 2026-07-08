# setup-antigravity-plus

Setup do **Gemini CLI 2.0** — extension com hooks, commands, policies, agents e skills.

## Filosofia

- Defesa em profundidade: **excludeTools** (manifest) + **hooks** (guardrails.sh) + **policies** (guardrails.toml)
- Agents existem como **contexto**, não como garantia — o guardrail real é o hook por ação
- Extension tier: policies **funcionam** (diferente do scope local de projeto, issue #18186)

## O que instala

| Componente | Onde | O que é |
|---|---|---|
| **Extension** | `~/.gemini/extensions/setup-antigravity/` | Manifest, hooks, commands, policies, agents, skills |
| **MCP** | `~/.gemini/config/mcp_config.json` | GitHub, K8s, Context7... global |
| **Projeto** | `.gemini/settings.json` + `.env` | Modelo, auth |
| **Instruções** | `GEMINI.md` (raiz do projeto) | Stack, regras, guardrails |

## Comece por aqui

```bash
# Pré-requisitos
npm install -g @google/gemini-cli
gemini --version
jq --version; bash --version        # bash 4.3+, jq

# Instalar
git clone <repo> && cd setup-antigravity-plus
bash setup.sh                       # Wizard interativo
# ou: bash setup.sh --answers respostas.env

# Reinicie a sessão do Gemini CLI para carregar a extension
```

## Estrutura

```
setup-antigravity-plus/
├── AGENTS.md              # Convenções deste repo
├── setup.sh               # Instalador (wizard + --answers)
├── answers.env.example    # Respostas para modo não-interativo
├── azure-pipelines.yml    # CI
├── templates/
│   ├── extension/         # Gemini CLI Extension 2.0
│   │   ├── gemini-extension.json    # Manifesto
│   │   ├── hooks/         # Guardrails (hooks.json + guardrails.sh + checks)
│   │   ├── commands/      # Custom commands (/adr, /validate, /review, etc)
│   │   ├── policies/      # Policy engine (guardrails.toml)
│   │   ├── agents/        # Perfis de agente
│   │   ├── skills/        # 17 skills por stack
│   │   └── GEMINI.md.tpl  # Template de instruções do projeto
│   ├── docs/              # ADR templates
│   └── references/        # Estrutura de diretórios de referência
└── tests/
    ├── setup.bats          # Testes BATS
    └── fixtures/
```

## Guardrails (3 camadas)

1. **excludeTools** no `gemini-extension.json`: `terraform destroy`, `kubectl delete ns`, `rm -rf /`, `git push --force`
2. **Hooks BeforeTool** (`hooks/hooks.json` → `guardrails.sh`): no-secrets, no-destroy, protect-env
3. **Policies** (`policies/guardrails.toml`): deny declarativo por subagent — **funcionam em extension**

## Custom Commands

| Comando | Descrição |
|---------|-----------|
| `/adr <desc>` | Planeja e gera ADR via architect |
| `/validate` | Roda validações (terraform/k8s/docker/shell) |
| `/review <adr>` | Revisa implementação contra ADR |
| `/harness` | Mostra estado dos guardrails |
| `/secaudit` | Auditoria de segurança read-only |

## Diferenças do setup anterior

| Problema | Correção |
|---|---|
| `settings.json` com MCPs + hooks misturados | MCP → global `mcp_config.json`; hooks → extension `hooks/hooks.json` |
| Plugin (formato inventado) | Extension (formato oficial: `gemini-extension.json`) |
| `hooks.json` declarativo (schema inventado) | `hooks/hooks.json` command-based com `${extensionPath}` |
| Role-based vendidas como garantia | Reframed como contexto; hooks + policies + excludeTools são o gate real |
| Policies só funcionavam global (issue #18186) | Extension tier **funciona** — policies são ativas |
| `AGENTS.md` no projeto | `GEMINI.md` (formato correto do Gemini CLI) |

## License

MIT
