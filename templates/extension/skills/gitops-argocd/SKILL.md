---
name: gitops-argocd
description: ArgoCD, Application/ApplicationSet, sync, drift, repos argocd-manifests-*
---

# GitOps com ArgoCD

## Princípio Central (Regra Inviolável)

O **Git é a fonte da verdade**. Mudanças em workloads K8s vão via **commit** nos
repos `argocd-manifests-production` / `argocd-manifests-qa`. O ArgoCD sincroniza.

- **PROIBIDO** `kubectl apply`, `kubectl patch`, `kubectl edit` direto em prod.
- Validação local antes do PR: `kubectl diff -f` ou `argocd app diff`.
- Drift (estado do cluster ≠ Git) → o ArgoCD reverte para o Git (self-heal).

## Estrutura dos Repos de Manifests

```
argocd-manifests-production/
├── apps/                     # Applications do ArgoCD (app-of-apps)
│   └── minha-app.yaml
└── minha-app/
    ├── deployment.yaml
    ├── service.yaml
    └── kustomization.yaml
```

## Application

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: minha-app
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://.../argocd-manifests-production.git
    targetRevision: main            # branch/tag fixa
    path: minha-app
  destination:
    server: https://kubernetes.default.svc
    namespace: minha-app
  syncPolicy:
    automated:
      prune: true                   # remove recursos que saíram do Git
      selfHeal: true                # reverte drift manual
    syncOptions:
      - CreateNamespace=true
```

## App-of-Apps / ApplicationSet

- **App-of-Apps**: uma Application raiz que aponta para `apps/`, onde cada
  arquivo é outra Application. Um repo governa muitos apps.
- **ApplicationSet**: gera Applications por gerador (lista, git, cluster) —
  ideal para multiplicar o mesmo app por ambiente/cluster.

## Fluxo de Mudança

1. Editar manifest/values no repo `argocd-manifests-*`.
2. `argocd app diff minha-app` (ou `kubectl diff -f`) local.
3. Abrir PR → revisão → merge em `main`.
4. ArgoCD detecta e sincroniza (auto ou `argocd app sync`).
5. Verificar health: `argocd app get minha-app`.

## Validação

```bash
argocd app diff minha-app          # diff Git × cluster
argocd app get minha-app           # health + sync status
kube-linter lint minha-app/        # lint dos manifests
```

## Pegadinhas

- `prune: true` sem cuidado remove recursos criados fora do Git — garanta que
  tudo que deve existir está versionado.
- `selfHeal: true` faz hotfix manual via kubectl ser revertido em segundos —
  é o comportamento desejado, não bug.
- `targetRevision: HEAD` segue o branch e pode puxar mudança não revisada; pin
  em tag/commit para releases críticas.
- Secrets nunca em plain no repo — use Sealed Secrets / External Secrets Operator.
- Namespace do ArgoCD Application (`metadata.namespace: argocd`) ≠ namespace de
  destino (`spec.destination.namespace`).
