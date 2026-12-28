# Kubernetes Installation Guide for PulseDuty Infrastructure Agent

This guide walks you through deploying PulseDuty Infrastructure Agent on a Kubernetes cluster using Helm.

## Prerequisites

- A running Kubernetes cluster
- Helm CLI installed and configured
- `kubectl` configured to access your cluster

## Steps

### 1. Clone and navigate to the Helm chart

```shell
git clone https://github.com/GadMugambi/pulseduty-agent-releases.git
cd pulseduty-agent-releases/deployment/helm/pulseduty-agent
```

### 2. Customize values.yaml

Edit `values.yaml` and set the required `secret.apiSecret`.
The secret must contain at least 16 characters. Generate a unique,
cryptographically random secret using:

    openssl rand -hex 32

Use the same secret when adding the server in PulseDuty.

Do not commit a values file containing a real API secret to version control.
Restrict access to the values file and Kubernetes Secrets.

Adjust image, service, and other settings as needed.

The chart uses the `latest` image with the `Always` pull policy by default.
For reproducible deployments, set `image.tag` to a published version
such as `v1.0.0`.

### 3. Deploy the Helm chart

```shell
helm install pulseduty-agent .
```

### 4. Verify deployment

```shell
kubectl get pods
kubectl get svc
```
