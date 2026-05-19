#!/usr/bin/env bash
set -euo pipefail

K8S_DIR="$(cd "$(dirname "$0")/k8s" && pwd)"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info()    { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*" >&2; }

require() {
  if ! command -v "$1" &>/dev/null; then
    error "'$1' is not installed or not in PATH"
    exit 1
  fi
}

require kubectl
require istioctl
require helm

info "Starting deployment from $K8S_DIR"

# ── 0. Istio service mesh setup ─────────────────────────────────────────────
info "Installing Istio into the cluster (profile: default)..."
istioctl install --set profile=default -y

info "Enabling automatic sidecar injection in namespace 'default'..."
kubectl label namespace default istio-injection=enabled --overwrite

info "Waiting for Istio control plane to be ready..."
kubectl rollout status deployment/istiod -n istio-system --timeout=120s

# ── 1. ConfigMap ────────────────────────────────────────────────────────────
info "Applying ConfigMap..."
kubectl apply -f "$K8S_DIR/configmap.yaml"

# ── 2. Deployment ───────────────────────────────────────────────────────────
info "Applying Deployment..."
kubectl apply -f "$K8S_DIR/deployment.yaml"

# ── 3. Service ──────────────────────────────────────────────────────────────
info "Applying Service..."
kubectl apply -f "$K8S_DIR/service.yaml"

# ── 4. DaemonSet ────────────────────────────────────────────────────────────
info "Applying DaemonSet..."
kubectl apply -f "$K8S_DIR/daemonset.yaml"

# ── 5. CronJob ──────────────────────────────────────────────────────────────
info "Applying CronJob..."
kubectl apply -f "$K8S_DIR/cronjob-log-archiver.yaml"

# ── 6. Istio Gateway ────────────────────────────────────────────────────────
info "Applying Istio Gateway..."
kubectl apply -f "$K8S_DIR/gateway.yaml"

# ── 7. Istio VirtualService ─────────────────────────────────────────────────
# POST /log: 2 s artificial delay + 1 s timeout → always times out (504).
# Envoy will retry up to 2 times; each retry also times out after 1 s.
info "Applying Istio VirtualService..."
kubectl apply -f "$K8S_DIR/virtualservice.yaml"

# ── 8. Istio DestinationRule ─────────────────────────────────────────────────
info "Applying Istio DestinationRule..."
kubectl apply -f "$K8S_DIR/destinationrule.yaml"

# ── 9. Prometheus (kube-prometheus-stack) ───────────────────────────────────
info "Adding prometheus-community Helm repo..."
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update prometheus-community

info "Installing kube-prometheus-stack into namespace 'monitoring'..."
helm upgrade --install prometheus prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  --values "$K8S_DIR/prometheus/values.yaml" \
  --wait \
  --timeout 5m

info "Applying monitors and Telemetry..."
kubectl apply -f "$K8S_DIR/prometheus/istio-monitors.yaml" \
              -f "$K8S_DIR/prometheus/telemetry.yaml" \
              -f "$K8S_DIR/prometheus/app-monitor.yaml"

# ── Wait for key components ─────────────────────────────────────────────────
info "Waiting for Deployment 'users-app' to roll out..."
if ! kubectl rollout status deployment/users-app --timeout=120s; then
  error "Deployment 'users-app' did not become ready in time"
  kubectl get pods -l app=users-app
  exit 1
fi

info "Waiting for DaemonSet 'log-agent' to roll out..."
if ! kubectl rollout status daemonset/log-agent --timeout=120s; then
  warn "DaemonSet 'log-agent' did not become ready in time"
fi

# ── Summary ─────────────────────────────────────────────────────────────────
echo ""
info "Deployment complete. Current resource status:"
kubectl get configmap users-app-config
kubectl get deployment users-app
kubectl get service users-app
kubectl get daemonset log-agent
kubectl get cronjob log-archiver
kubectl get gateway users-app-gateway
kubectl get virtualservice users-app
kubectl get destinationrule users-app
echo ""
warn "Fault injection is active on POST /log: 2 s delay + 1 s timeout → 504 (up to 2 retries)"
echo ""
info "Prometheus UI: kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090"
