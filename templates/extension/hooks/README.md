# Guardrail Harness — hooks BeforeTool do Gemini CLI

Este diretório é o **harness**: a camada que torna as regras do projeto
**impostas por máquina**, não confiança na prosa do agente.

## Como funciona

```
Agente pede write_file/replace/run_shell_command
        │
        ▼
Gemini CLI dispara o hook BeforeTool ──▶ guardrails.sh
        │                                     │
        │  (JSON no stdin)                    ▼
        │                              lê registry.json
        │                              roda checks/NN-*.sh aplicáveis
        │                                     │
        │              exit 2 + stderr ◀──────┘ (algum check falhou)
        ▼
Tool BLOQUEADA — o motivo volta pro agente como erro de tool
```

- `guardrails.sh` — runner. Lê o JSON do `BeforeTool`, extrai `tool_name` e
  `tool_input`, roda os checks. **Nunca muda** ao adicionar regra.
- `registry.json` — lista de checks: qual script, prioridade e em quais tools
  (`on`) dispara.
- `lib/common.sh` — helpers (classificação de arquivo, `block`/`pass`).
- `checks/NN-*.sh` — as regras. `exit 0` libera, `exit != 0` bloqueia.

## Contrato do hook (Gemini CLI)

| Saída do runner | Efeito |
|-----------------|--------|
| `exit 0` | Libera a tool |
| `exit 2` + `stderr` | **Bloqueia** a tool; `stderr` é o motivo enviado ao agente |
| outro exit | Warning não-fatal; a tool prossegue |

> Regra de ouro do Gemini CLI: o `stdout` do hook deve ser JSON ou vazio.
> Todo texto de diagnóstico vai para `stderr`. Por isso bloqueamos via exit 2.

## Adicionar uma regra nova

1. Crie `checks/50-minha-regra.sh` (dê `source` em `lib/common.sh`, use
   `block`/`pass`).
2. Adicione a entrada em `registry.json` com `on` = tools que disparam.
3. Pronto — vale na próxima tool call. `guardrails.sh` não é tocado.

## Checks incluídos

| id | dispara em | o que faz |
|----|-----------|-----------|
| `protect-env` | `write_file`, `replace` | Barra escrita em `.env` (permite `.env.example`) |
| `no-destroy` | `run_shell_command` | Barra `terraform destroy`, `kubectl delete namespace`, `git push --force`, `rm -rf /`, `drop database` |
| `no-secrets` | `write_file`, `replace` | Barra secret hardcoded (AWS key, PEM, tokens) |
