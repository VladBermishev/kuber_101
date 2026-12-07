#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
profile=sentiment
minikube start -p "$profile" --driver=docker --nodes=2 --cpus=4 --memory=8192mb
minikube -p "$profile" addons enable ingress
minikube -p "$profile" addons enable metrics-server
docker build -t sentiment:1.0 .
bytes=$(docker image inspect sentiment:1.0 --format '{{.Size}}')
echo "sentiment:1.0 = $bytes bytes"
if (( bytes >= 150000000 )); then
  echo "Image exceeds the project size limit (<150000000 bytes). Application manifests have not been applied." >&2
  exit 1
fi
minikube -p "$profile" image load sentiment:1.0 --overwrite=true
k=(kubectl --context "$profile")
"${k[@]}" create namespace sentiment --dry-run=client -o yaml | "${k[@]}" apply -f -
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts --force-update
helm repo update prometheus-community
helm upgrade --install prometheus prometheus-community/kube-prometheus-stack \
  --kube-context "$profile" -n monitoring --create-namespace --wait --timeout 15m \
  --set grafana.sidecar.dashboards.searchNamespace=ALL \
  --set grafana.sidecar.datasources.uid=prometheus
"${k[@]}" -n sentiment apply -f k8s/application.yaml
"${k[@]}" -n sentiment apply -k monitoring
"${k[@]}" -n sentiment rollout restart deployment/sentiment
"${k[@]}" -n sentiment rollout status deployment/sentiment --timeout=5m
"${k[@]}" get nodes
"${k[@]}" -n sentiment get pods,svc,ingress,hpa -o wide
