# Configuração do Projeto — Gemini CLI

> Gerado por setup-antigravity-plus v2.0.0 — Extension instalada via `gemini extensions link`

## Stack

- **Perfil**: {{PROFILE}}
- **Clouds**: {{CLOUDS}}
- **Linguagens**: {{LANGUAGES}}
- **IaC**: {{IAC}}
- **Kubernetes**: {{USE_K8S}}
- **CI/CD**: {{CICD}}
- **Bancos**: {{DBS}}
- **Docker**: {{USE_DOCKER}}
- **VCS**: {{VCS}}

## Agents

| Agent | Descrição |
|-------|-----------|
{{AGENTS_TABLE}}

## Skills Instaladas

{{SKILLS_LIST}}

## Identidade dos Agents

Cada agente se identifica no início da resposta:
- `@architect` → inicia com "**@architect** atuando"
- `@developer` → inicia com "**@developer** atuando"
- `@devops-engineer` → inicia com "**@devops-engineer** atuando"
- `@reviewer` → inicia com "**@reviewer** atuando"
- `@secops` → inicia com "**@secops** atuando"
- `@tester` → inicia com "**@tester** atuando"

Se você não vir essa identidade, o setup pode não ter carregado corretamente.

## Guardrails

Três camadas de defesa em profundidade (extension tier):

1. **excludeTools** no manifest: `terraform destroy`, `kubectl delete namespace`, `rm -rf /`, `git push --force` — bloqueados no schema, sem execução.
2. **Hooks BeforeTool** (`hooks/hooks.json`): guardrails.sh + checks (no-secrets, no-destroy, protect-env) — disparam por ação, independente de agente.
3. **Policies** (`policies/guardrails.toml`): deny declarativo — funcionam em extension (tier 2, diferente do scope local de projeto).

Os hooks e policies disparam independentemente de qual agente invocou a tool — é o gate real.

## Custom Commands

| Comando | Descrição |
|---------|-----------|
| `/adr <desc>` | Planeja e gera ADR via architect |
| `/validate` | Roda validações (terraform/k8s/docker/shell) |
| `/review <adr>` | Revisa implementação contra o ADR |
| `/harness` | Mostra estado dos guardrails |
| `/secaudit` | Auditoria de segurança read-only |

## Modelo

- **Modelo padrão**: `{{MODEL}}`

## Regras do Projeto

1. **Código = Teste** — Toda feature deve ter testes correspondentes.
2. **Valide antes de commitar** — Rode linters/testes antes de abrir PR.
3. **Secrets** — NUNCA hardcode. Use variáveis de ambiente ou secret managers.
4. **Conventional Commits** — feat:, fix:, docs:, chore:, refactor:, test:, ci:.
5. **PRs pequenos** — Máximo ~300 linhas. Mudanças grandes passam por ADR primeiro.
6. **Não afirme estado sem verificar** — Sempre confirme com ferramentas antes de afirmar.
7. **Não invente flags/opções de CLI** — Consulte --help ou documentação.

## GitOps (se aplicável)

- Mudanças em workloads K8s via commit nos repos de manifests.
- **PROIBIDO** `kubectl apply`/`patch` direto em produção.
- Validação local: `kubectl diff -f` ou `argocd app diff`.
