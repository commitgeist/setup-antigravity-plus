---
name: helm
description: Helm charts, values por ambiente, releases versionadas, pin de versão
---

# Helm — Charts e Releases

## Regras Invioláveis

- **Versão fixa** de chart sempre — nunca faixa aberta. `version: 45.7.1`.
- Dependências (`Chart.yaml`) com versão exata + `helm dependency build`.
- Values separados por ambiente: `values.yaml` (base) + `values-{dev,qa,prod}.yaml`.
- **Nunca** `helm install/upgrade` direto em prod fora do fluxo GitOps — o
  ArgoCD renderiza o chart; mudança vai via commit.

## Estrutura

```
chart/
├── Chart.yaml            # apiVersion: v2, version fixa, appVersion
├── values.yaml           # defaults seguros
├── values-prod.yaml      # override de prod
└── templates/
    ├── deployment.yaml
    ├── service.yaml
    ├── hpa.yaml
    └── _helpers.tpl
```

## Chart.yaml

```yaml
apiVersion: v2
name: minha-app
version: 1.4.2          # versão do CHART (SemVer) — bump a cada mudança
appVersion: "2.3.0"     # versão da APLICAÇÃO empacotada
dependencies:
  - name: postgresql
    version: 15.5.38    # EXATA, nunca ">= x"
    repository: https://charts.bitnami.com/bitnami
```

## Validação (antes de qualquer PR)

```bash
helm lint chart/ -f chart/values-prod.yaml
helm template chart/ -f chart/values-prod.yaml | kube-linter lint -   # renderiza + lint
helm dependency build chart/
# diff contra o que está no cluster (via plugin)
helm diff upgrade minha-app chart/ -f chart/values-prod.yaml
```

## Values por Ambiente

```yaml
# values.yaml (base)
image:
  repository: prcp1zu1acr001.azurecr.io/minha-app
  tag: ""                # obrigatório vir do override — nunca latest
replicaCount: 2
resources:
  requests: { cpu: 100m, memory: 128Mi }   # realistas p/ HPA/autoscaler
  limits:   { cpu: 500m, memory: 512Mi }
```

```yaml
# values-prod.yaml
replicaCount: 3
image:
  tag: "2.3.0@sha256:abc..."   # pin por SHA em prod
```

## Integração com ArgoCD

O Application do ArgoCD aponta para o chart + values do ambiente. O deploy é
`git commit` no repo `argocd-manifests-*`, não `helm upgrade` manual.

## Pegadinhas

- `helm upgrade --install` fora do GitOps causa drift — o ArgoCD reverte.
- `tag: latest` quebra rollback e cache de imagem — sempre SHA/versão.
- Secrets em values = vazamento; use External Secrets / Sealed Secrets.
- `helm rollback` só funciona se as releases anteriores existirem no histórico.
