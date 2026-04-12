# Users App — Kubernetes Deployment

A simple Python web API deployed on Kubernetes.

## Prerequisites

- [Docker](https://docs.docker.com/get-docker/)
- [kubectl](https://kubernetes.io/docs/tasks/tools/) configured against a running cluster (e.g. `minikube`, `kind`, or a cloud cluster)
- [Istio](https://istio.io/latest/docs/setup/install/) installed in the cluster (`istioctl install --set profile=demo`)

## Quick Start

### 1. Build the Docker image

```bash
docker build -t users-app:latest app/
```

### 2. Deploy everything

```bash
bash deploy.sh
```

The script applies all manifests in order and waits for key components to become ready:

| Resource | Kind | Purpose |
|---|---|---|
| `users-app-config` | ConfigMap | App configuration (log level, port, …) |
| `users-app` | Deployment | 3-replica web API |
| `users-app` | Service | ClusterIP load balancer (port 80 → 5000) |
| `log-agent` | DaemonSet | Tails app logs on every node |
| `log-archiver` | CronJob | Archives logs every 10 minutes |
| `users-app-gateway` | Gateway | Istio ingress gateway, HTTP port 80 |
| `users-app` | VirtualService | Routes gateway traffic to the users-app Service |

### 3. Access the API

Via Istio ingress gateway:

```bash
export INGRESS_HOST=$(kubectl -n istio-system get service istio-ingressgateway -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
curl http://$INGRESS_HOST/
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
│   ├── gateway.yaml
│   ├── service.yaml
│   └── virtualservice.yaml
└── deploy.sh             # One-shot deployment script
```
