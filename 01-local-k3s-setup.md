# Phase 1: Local k3s Setup Guide

## What is k3s?

k3s is a lightweight Kubernetes distribution designed for production workloads in resource-constrained environments. It's perfect for development, edge computing, and small to medium production deployments.

**Key differences from full Kubernetes:**
- Single binary (~50MB vs ~1GB)
- Built-in SQLite database (can use external databases)
- Includes Traefik ingress controller by default
- Automatic TLS certificate management
- Lower memory footprint (~512MB vs ~2GB)

## Step 1: Install k3s on macOS

### 1.1 Install k3s using the official installer

```bash
# Download and install k3s
curl -sfL https://get.k3s.io | sh -

# Alternative: Install using Homebrew (recommended for macOS)
brew install k3s
```

### 1.2 Start k3s server

```bash
# Start k3s server (this will run in the foreground)
sudo k3s server

# Or run as a service (recommended)
sudo brew services start k3s
```

### 1.3 Configure kubectl

```bash
# Copy k3s kubeconfig to default kubectl location
mkdir -p ~/.kube
sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
sudo chown $(id -u):$(id -g) ~/.kube/config

# Verify connection
kubectl get nodes
```

**Expected output:**
```
NAME        STATUS   ROLES                  AGE   VERSION
your-mac    Ready    control-plane,master   1m    v1.28.x+k3s1
```

## Step 2: Understanding k3s Components

### 2.1 Built-in Components

k3s comes with several components pre-installed:

1. **Traefik Ingress Controller**: Handles HTTP/HTTPS routing (replaces your nginx-proxy)
2. **CoreDNS**: Provides DNS resolution within the cluster
3. **Flannel CNI**: Container network interface for pod networking
4. **Local Path Provisioner**: Provides persistent storage using local directories

### 2.2 Verify Components

```bash
# Check all system pods are running
kubectl get pods -n kube-system

# Check Traefik ingress controller
kubectl get pods -n kube-system | grep traefik

# Check available storage classes
kubectl get storageclass
```

## Step 3: Install cert-manager for SSL Certificates

### 3.1 What is cert-manager?

cert-manager is a Kubernetes add-on that automates the management and issuance of TLS certificates from various issuing sources (Let's Encrypt, HashiCorp Vault, etc.). It replaces your acme-companion container.

### 3.2 Install cert-manager using Helm

```bash
# Install Helm if not already installed
brew install helm

# Add cert-manager Helm repository
helm repo add jetstack https://charts.jetstack.io
helm repo update

# Install cert-manager
kubectl create namespace cert-manager
helm install cert-manager jetstack/cert-manager \
  --namespace cert-manager \
  --version v1.13.0 \
  --set installCRDs=true
```

### 3.3 Verify cert-manager installation

```bash
# Check cert-manager pods
kubectl get pods -n cert-manager

# Expected output: 3 pods running (cert-manager, webhook, cainjector)
```

## Step 4: Configure Local DNS for Development

### 4.1 Understanding the DNS Challenge

In your current setup, you use domains like `ubiqus.local` and `ecard.ubiqus.me`. For local Kubernetes development, we need to:

1. Map these domains to localhost
2. Configure Traefik to route based on hostnames

### 4.2 Update /etc/hosts file

```bash
# Edit hosts file
sudo nano /etc/hosts

# Add these lines:
127.0.0.1 ubiqus.local
127.0.0.1 ecard.ubiqus.me
127.0.0.1 api.ubiqus.local
```

### 4.3 Alternative: Use nip.io for dynamic DNS

Instead of editing hosts file, you can use nip.io which provides wildcard DNS:

- `ubiqus.127.0.0.1.nip.io` resolves to `127.0.0.1`
- `ecard.127.0.0.1.nip.io` resolves to `127.0.0.1`

## Step 5: Create Development Namespace

### 5.1 Understanding Kubernetes Namespaces

Namespaces provide a way to divide cluster resources between multiple users or environments. Think of them as virtual clusters within your physical cluster.

```bash
# Create namespace for your application
kubectl create namespace ubiqus-dev

# Set as default namespace (optional)
kubectl config set-context --current --namespace=ubiqus-dev

# Verify namespace
kubectl get namespaces
```

## Step 6: Test Basic Functionality

### 6.1 Deploy a test application

```bash
# Create a simple test deployment
kubectl create deployment hello-k3s --image=nginx:alpine -n ubiqus-dev

# Expose the deployment
kubectl expose deployment hello-k3s --port=80 --type=ClusterIP -n ubiqus-dev

# Check if pod is running
kubectl get pods -n ubiqus-dev
```

### 6.2 Create a test Ingress

Create a file `test-ingress.yaml`:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: hello-k3s-ingress
  namespace: ubiqus-dev
  annotations:
    kubernetes.io/ingress.class: traefik
spec:
  rules:
  - host: test.127.0.0.1.nip.io
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: hello-k3s
            port:
              number: 80
```

Apply the ingress:

```bash
kubectl apply -f test-ingress.yaml
```

### 6.3 Test the setup

```bash
# Test the ingress
curl http://test.127.0.0.1.nip.io

# You should see the nginx welcome page
```

## Step 7: Understanding Traefik Dashboard (Optional)

### 7.1 Enable Traefik Dashboard

```bash
# Create ingress for Traefik dashboard
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: traefik-dashboard
  namespace: kube-system
  annotations:
    kubernetes.io/ingress.class: traefik
spec:
  rules:
  - host: traefik.127.0.0.1.nip.io
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: traefik
            port:
              number: 9000
EOF
```

### 7.2 Access Dashboard

Open browser and go to: `http://traefik.127.0.0.1.nip.io`

This dashboard shows:
- Active routes
- Services
- Middlewares
- Health status

## Step 8: Clean Up Test Resources

```bash
# Remove test resources
kubectl delete deployment hello-k3s -n ubiqus-dev
kubectl delete service hello-k3s -n ubiqus-dev
kubectl delete ingress hello-k3s-ingress -n ubiqus-dev
```

## Troubleshooting Common Issues

### Issue 1: k3s server won't start
```bash
# Check if port 6443 is already in use
sudo lsof -i :6443

# Stop any existing k3s processes
sudo pkill k3s
```

### Issue 2: kubectl connection refused
```bash
# Check k3s service status
sudo systemctl status k3s

# Restart k3s
sudo systemctl restart k3s
```

### Issue 3: Pods stuck in Pending state
```bash
# Check node resources
kubectl describe node

# Check pod events
kubectl describe pod <pod-name> -n <namespace>
```

## Next Steps

Once you have k3s running locally with cert-manager installed, you're ready to proceed to Phase 2: Application Containerization, where we'll create Kubernetes manifests for your Drupal backend and React frontend applications.

## Key Concepts Summary

- **k3s**: Lightweight Kubernetes distribution
- **Traefik**: Ingress controller for HTTP/HTTPS routing
- **cert-manager**: Automatic SSL certificate management
- **Namespace**: Virtual cluster for resource isolation
- **Ingress**: Rules for external access to services
- **Service**: Stable network endpoint for pods
- **Pod**: Smallest deployable unit in Kubernetes
