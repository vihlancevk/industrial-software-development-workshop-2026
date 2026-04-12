# Users App — Kubernetes Deployment

A simple Python web API deployed on Kubernetes.

## Prerequisites

- [Docker](https://docs.docker.com/get-docker/)
- [kubectl](https://kubernetes.io/docs/tasks/tools/) configured against a running cluster (e.g. `minikube`, `kind`, or a cloud cluster)
- [istioctl](https://istio.io/latest/docs/setup/install/istioctl/) available in `PATH` — the deploy script installs Istio into the cluster automatically

## Quick Start

### 1. Build the Docker image

```bash
docker build -t users-app:latest app/
```

### 2. Deploy everything

```bash
bash deploy.sh
```

The script first sets up the Istio service mesh, then applies all manifests in order and waits for key components to become ready:

| Step | Resource | Kind | Purpose |
|------|---|---|---|
| 0 | `istiod` | Istio control plane | Installs Istio (`profile=default`), enables sidecar injection on namespace `default`, waits for `istiod` to be ready |
| 1 | `users-app-config` | ConfigMap | App configuration (log level, port, …) |
| 2 | `users-app` | Deployment | 3-replica web API |
| 3 | `users-app` | Service | ClusterIP load balancer (port 80 → 5000) |
| 4 | `log-agent` | DaemonSet | Tails app logs on every node |
| 5 | `log-archiver` | CronJob | Archives logs every 10 minutes |
| 6 | `users-app-gateway` | Gateway | Istio ingress gateway, HTTP port 80 |
| 7 | `users-app` | VirtualService | Routes known paths to users-app; fault injection + timeout + retries on `POST /log`; returns 404 for all others |
| 8 | `users-app` | DestinationRule | LEAST_CONN balancing, connection pool limits, ISTIO_MUTUAL mTLS |

### 3. Access the API

Get the Istio ingress NodePort and the cluster IP:

```bash
export MINIKUBE_IP=$(minikube ip)
export INGRESS_PORT=$(kubectl -n istio-system get service istio-ingressgateway -o jsonpath='{.spec.ports[?(@.port==80)].nodePort}')
export GATEWAY=$MINIKUBE_IP:$INGRESS_PORT
```

Or, if your cluster assigns an external IP (cloud / `minikube tunnel`):

```bash
export GATEWAY=$(kubectl -n istio-system get service istio-ingressgateway -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
```

#### API endpoints

| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/` | Welcome message |
| `GET` | `/status` | Health check — returns `{"status":"ok"}` |
| `POST` | `/log` | Append a message to the log file _(fault injection active — see below)_ |
| `GET` | `/logs` | Retrieve the log file contents |

Any other path (e.g. `/wrong`) is rejected by the Istio VirtualService with **404 Not Found** before the request reaches the application.

#### Fault injection on `POST /log`

The VirtualService injects the following behaviour for every `POST /log` request:

| Policy | Value | Effect |
|--------|-------|--------|
| Artificial delay | 2 s (100 % of requests) | Envoy holds the request for 2 seconds before forwarding it |
| Request timeout | 1 s | The overall deadline expires before the delay finishes → **504 Gateway Timeout** |
| Retry attempts | 2 | Envoy retries up to 2 times; each attempt also times out after 1 s |

This configuration intentionally causes `POST /log` to always fail with a timeout, which is useful for testing circuit-breaker and observability tooling.

```bash
curl http://$GATEWAY/          # 200
curl http://$GATEWAY/status    # 200
curl http://$GATEWAY/wrong     # 404 (returned by Envoy, not the app)
```

Or with port-forward (no Istio ingress needed):

```bash
kubectl port-forward service/users-app 5000:80
```

Then open <http://localhost:5000>.

## Project Structure

```
.
├── app/                  # Python application source
│   ├── Dockerfile
│   ├── main.py
│   └── requirements.txt
├── k8s/                  # Kubernetes manifests
│   ├── configmap.yaml
│   ├── cronjob-log-archiver.yaml
│   ├── daemonset.yaml
│   ├── deployment.yaml
│   ├── destinationrule.yaml
│   ├── gateway.yaml
│   ├── service.yaml
│   └── virtualservice.yaml
└── deploy.sh             # One-shot deployment script
```
