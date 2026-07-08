---
name: observability
description: Prometheus, Grafana, Loki, Tempo, OpenCost — métricas, logs, traces, alertas
---

# Observabilidade — Métricas, Logs, Traces

Stack no namespace `observability`: **Prometheus** (métricas), **Grafana**
(dashboards), **Loki** (logs), **Tempo** (traces), **OpenCost** (custo).

## Os Três Pilares

| Pilar | Ferramenta | Pergunta que responde |
|-------|-----------|-----------------------|
| Métricas | Prometheus | "Está saudável? Quão rápido/quanto?" |
| Logs | Loki | "O que aconteceu exatamente?" |
| Traces | Tempo | "Onde o tempo foi gasto na requisição?" |

## Instrumentação (RED + USE)

- **RED** (serviços): **R**ate, **E**rrors, **D**uration.
- **USE** (recursos): **U**tilization, **S**aturation, **E**rrors.

Exponha `/metrics` (Prometheus format). Correlacione logs e traces por
`trace_id` — todo log estruturado deve carregar o `trace_id`.

## ServiceMonitor (scrape via Prometheus Operator)

```yaml
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: minha-app
  namespace: observability
  labels:
    release: prometheus     # precisa casar com o selector do Prometheus
spec:
  selector:
    matchLabels:
      app.kubernetes.io/name: minha-app
  endpoints:
    - port: metrics
      interval: 30s
      path: /metrics
```

## Alertas (PrometheusRule)

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: minha-app-alerts
  namespace: observability
spec:
  groups:
    - name: minha-app.rules
      rules:
        - alert: HighErrorRate
          expr: |
            sum(rate(http_requests_total{status=~"5..",app="minha-app"}[5m]))
            / sum(rate(http_requests_total{app="minha-app"}[5m])) > 0.05
          for: 10m
          labels: { severity: critical }
          annotations:
            summary: "Taxa de erro 5xx > 5% em minha-app"
            runbook_url: "https://.../runbooks/high-error-rate"
```

- Alerte sobre **sintoma** (erro/latência do usuário), não só causa (CPU).
- Todo alerta com `for:` (evita flapping) e `runbook_url`.
- Severidade: `critical` (acorda alguém) vs `warning` (horário comercial).

## Golden Signals (SRE)

Latência, Tráfego, Erros, Saturação. Dashboards e SLOs partem daqui. Defina SLO
(ex: 99.9% de requests < 300ms em 30d) e alerte por **burn rate** do error budget.

## Custo (OpenCost)

- Métricas de custo por namespace/workload no Grafana.
- Cruze custo × utilização para achar over-provisioning (requests altos demais).

## Pegadinhas

- `ServiceMonitor` sem o label `release` correto não é descoberto pelo Prometheus.
- Loki: alta cardinalidade de labels (ex: user_id como label) explode o índice —
  use labels de baixa cardinalidade, o resto vai no conteúdo do log.
- Traces sem sampling adequado geram custo/volume enorme — configure sampling.
- Retenção: métricas (curto+downsampling), logs (médio), traces (curto).
