# Homelab GitOps Platform

GitOps learning project using:

- Kubernetes K3s
- Flannel CNI
- Argo CD
- Kustomize
- Helm
- Jenkins
- Prometheus and Grafana

## Application

Podinfo, a sample Kubernetes microservice.

## Environments

- Development: podinfo-dev
- Production: podinfo-prod

Both environments share a common Kubernetes base.

## Render

Development:

kubectl kustomize applications/podinfo/overlays/dev

Production:

kubectl kustomize applications/podinfo/overlays/prod

## Deployment

Argo CD Applications (in `argocd/`), tracking the `dev/v1` branch:

- `podinfo-dev`: Kustomize dev overlay, auto-sync with self-heal
- `podinfo-helm`: upstream Podinfo chart 6.15.0 with values from `helm/values/podinfo-helm.yaml`, manual sync
- `podinfo-prod`: not yet created

## Demo API

`demo-api/` is a FastAPI service used for the CI milestone.

    cd demo-api
    python3 -m venv .venv
    .venv/bin/pip install -r requirements-dev.txt
    .venv/bin/python -m pytest -q
    docker build -t demo-api:local .
