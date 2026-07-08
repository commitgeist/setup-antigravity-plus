# setup-antigravity-plus

Setup do Gemini CLI 2.0 para projetos — extension + MCP global + hooks + commands + policies.

## Filosofia

Este setup foi construído sabendo das diferenças entre a extension API e outras abordagens:

- **Extension tier**: `gemini-extension.json` com `excludeTools` no manifesto, `hooks/hooks.json` command-based, `policies/*.toml` ativas (diferente de scope local de projeto).
- **Tool whitelist nos agents** funciona durante delegação, mas o main agent tem tools completas.
- **O guardrail real é triplo**: excludeTools (schema) + hooks (runtime) + policies (declarativo).

Agents existem como **contexto**, não como garantia.

## Estrutura do Repo

```
setup-antigravity-plus/
├── AGENTS.md              # Este arquivo — convenções do repo
├── setup.sh               # Instalador (wizard + --answers)
├── answers.env.example    # Respostas para modo não-interativo
├── azure-pipelines.yml    # CI
├── templates/
│   ├── extension/         # Gemini CLI Extension 2.0
│   │   ├── gemini-extension.json    # Manifesto
│   │   ├── hooks/         # Hooks (command-based, guardrails.sh + checks)
│   │   ├── commands/      # 5 custom commands
│   │   ├── policies/      # guardrails.toml (ativas em extension)
│   │   ├── agents/        # Perfis de agente (contexto)
│   │   ├── skills/        # Conhecimento por stack
│   │   └── GEMINI.md.tpl  # GEMINI.md template para projetos
│   ├── docs/              # ADR templates
│   └── references/        # Estrutura de diretórios de referência
└── tests/
    ├── setup.bats          # Testes BATS
    └── fixtures/
```

## Instalação

```bash
bash setup.sh                    # Wizard interativo
bash setup.sh --answers respostas.env  # Não-interativo
```

O setup instala:
1. **Extension** em `~/.gemini/extensions/setup-antigravity/` (manifest + hooks + commands + policies + agents + skills)
2. **Link** via `gemini extensions link` (ou instrução manual se CLI ausente)
3. **MCP global** em `~/.gemini/config/mcp_config.json`
4. **GEMINI.md** no projeto (convenções locais)
5. `.gemini/settings.json` (projeto) + `.env` (auth)

## Guardrails (3 camadas)

1. **excludeTools** no manifesto: bloqueia comandos destrutivos no schema
2. **Hooks BeforeTool** (`hooks/hooks.json`): `guardrails.sh` com checks (no-secrets, no-destroy, protect-env) — disparam por ação, independente de agente
3. **Policies** (`policies/guardrails.toml`): deny declarativo — **funcionam em extension tier** (tier 2)

## Dicas de Adaptação (suas)

- Ao adicionar regra nova: crie `hooks/checks/NN-nome.sh` + entrada em `hooks/registry.json`. Nunca toque em `guardrails.sh`.
- Para desativar um check: mude `"enabled": false` no registry.json.
- Policies em extension são ativas — ao contrário do scope local de projeto.
- `gemini-extension.json` aceita `mcpServers` inline, mas MCPs sensíveis (tokens) ficam melhor no `mcp_config.json` global.
- Após modificar a extension, reinicie a sessão do Gemini CLI.
- `gemini extensions list` mostra extensions instaladas; `gemini extensions unlink <path>` remove.

## Skills

Skills instaladas condicionalmente por stack (cloud, linguagem, IaC, etc).
Cada skill é um `SKILL.md` com frontmatter `name:` + `description:`.

## Erros Conhecidos do setup-anterior (corrigidos aqui)

| Problema | Correção |
|----------|----------|
| `settings.json` com MCPs + hooks misturados | MCP vai para global `mcp_config.json`; hooks vão para extension `hooks/hooks.json` |
| Plugin (plugin.json) — formato inventado | Extension (gemini-extension.json) — formato oficial |
| `hooks.json` declarativo (schema inventado) | `hooks/hooks.json` command-based com `${extensionPath}` |
| Role-based permissions vendidas como garantia | Reframed como mitigação; excludeTools + hooks + policies são o gate real |
| Policies de projeto inertes (issue #18186) | Extension policies funcionam (tier 2) |
| AGENTS.md no projeto (nome errado) | GEMINI.md — nome correto do Gemini CLI |
| Instalação manual (cp -a) | `gemini extensions link` — symlink gerenciado pelo CLI |
