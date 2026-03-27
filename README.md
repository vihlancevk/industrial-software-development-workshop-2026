# Users App — Kubernetes Deployment

A simple Python web API deployed on Kubernetes.

## Prerequisites

- [Docker](https://docs.docker.com/get-docker/)
- [kubectl](https://kubernetes.io/docs/tasks/tools/) configured against a running cluster (e.g. `minikube`, `kind`, or a cloud cluster)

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

### 3. Access the API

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
│   └── service.yaml
└── deploy.sh             # One-shot deployment script
```
