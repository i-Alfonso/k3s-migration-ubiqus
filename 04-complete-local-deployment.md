# Phase 4: Complete Local Deployment Guide

## Overview

This guide walks you through deploying the complete application stack (Drupal backend + React frontend) to your local k3s cluster, replacing the FlowLB load balancer with Kubernetes native load balancing.

## Prerequisites Checklist

Before starting, ensure you have completed:
- ✅ k3s installed and running locally
- ✅ cert-manager installed for SSL certificates
- ✅ kubectl configured to connect to k3s cluster
- ✅ Gitea registry credentials available
- ✅ Local DNS configured (hosts file or nip.io)

## Step 1: Prepare Your Environment

### 1.1 Verify k3s Status

```bash
# Check k3s is running
kubectl get nodes

# Check system pods
kubectl get pods -n kube-system

# Verify Traefik ingress controller
kubectl get pods -n kube-system | grep traefik
```

### 1.2 Create Namespace and Set Context

```bash
# Create development namespace
kubectl create namespace ubiqus-dev

# Set as default namespace
kubectl config set-context --current --namespace=ubiqus-dev

# Verify namespace
kubectl get namespaces
```

## Step 2: Deploy Database Layer

### 2.1 Apply Storage Resources

```bash
# Navigate to k8s-migration directory
cd /Users/i.alfonso.garcia/Documents/France/Ubiqus/AndOr/ubiqus-development/k8s-migration

# Apply persistent volume claims
kubectl apply -f - <<EOF
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: drupal-files-pvc
  namespace: ubiqus-dev
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 5Gi
  storageClassName: local-path

---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: drupal-database-pvc
  namespace: ubiqus-dev
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 10Gi
  storageClassName: local-path

---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: drupal-settings-pvc
  namespace: ubiqus-dev
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
  storageClassName: local-path
EOF

# Verify PVCs
kubectl get pvc
```

### 2.2 Deploy MariaDB Database

```bash
# Apply MariaDB configuration and secrets
kubectl apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: drupal-secrets
  namespace: ubiqus-dev
type: Opaque
data:
  DB_PASS_ROOT: MHBlbi5zZXNhbTM=  # 0pen.sesam3
  DB_PASS: VWJpcXVzLm1lUGFzc3dvcmQ=  # Ubiqus.mePassword
  DRUPAL_ACCOUNT_PASS: cGFzc3dvcmQ=  # password

---
apiVersion: v1
kind: ConfigMap
metadata:
  name: drupal-config
  namespace: ubiqus-dev
data:
  PROJECT_NAME: "ubiqus"
  DOMAIN: "local"
  DOMAINS_ALLOWED: "ubiqus.127.0.0.1.nip.io"
  DB_NAME: "ubiqusme"
  DB_USER: "ubiqusmeUser"
  DB_PORT: "3306"
  DB_TYPE: "mysql"
  DB_HOST: "mariadb-service"
  DRUPAL_LANGCODE: "en"
  DRUPAL_SITE_NAME: "ubiqus.me"
  DRUPAL_SITE_MAIL: "isaac.gasi@gmail.com"
  DRUPAL_ACCOUNT_NAME: "root"
  DRUPAL_ACCOUNT_MAIL: "isaac.gasi@gmail.com"
  DRUPAL_PROFILE: "standard"
  HASH_ENV: "k8s-local"
  ROOT: "/var/www/html/web"
  BASE_PATH: "/var/www/html"

---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: mariadb
  namespace: ubiqus-dev
spec:
  replicas: 1
  selector:
    matchLabels:
      app: mariadb
  template:
    metadata:
      labels:
        app: mariadb
    spec:
      containers:
      - name: mariadb
        image: mariadb:10.7
        ports:
        - containerPort: 3306
        env:
        - name: MYSQL_ROOT_PASSWORD
          valueFrom:
            secretKeyRef:
              name: drupal-secrets
              key: DB_PASS_ROOT
        - name: MYSQL_DATABASE
          valueFrom:
            configMapKeyRef:
              name: drupal-config
              key: DB_NAME
        - name: MYSQL_USER
          valueFrom:
            configMapKeyRef:
              name: drupal-config
              key: DB_USER
        - name: MYSQL_PASSWORD
          valueFrom:
            secretKeyRef:
              name: drupal-secrets
              key: DB_PASS
        volumeMounts:
        - name: database-storage
          mountPath: /var/lib/mysql
        livenessProbe:
          exec:
            command:
            - mysqladmin
            - ping
            - -h
            - localhost
          initialDelaySeconds: 30
          timeoutSeconds: 5
        readinessProbe:
          exec:
            command:
            - mysql
            - -h
            - localhost
            - -u
            - root
            - -p\$MYSQL_ROOT_PASSWORD
            - -e
            - "SELECT 1"
          initialDelaySeconds: 10
          timeoutSeconds: 5
      volumes:
      - name: database-storage
        persistentVolumeClaim:
          claimName: drupal-database-pvc

---
apiVersion: v1
kind: Service
metadata:
  name: mariadb-service
  namespace: ubiqus-dev
spec:
  selector:
    app: mariadb
  ports:
  - port: 3306
    targetPort: 3306
  type: ClusterIP
EOF

# Wait for MariaDB to be ready
kubectl wait --for=condition=ready pod -l app=mariadb --timeout=300s
```

## Step 3: Deploy Drupal Backend

### 3.1 Create Gitea Registry Secret

**IMPORTANT**: Replace the placeholders with your actual Gitea credentials:

```bash
# Create secret for Gitea registry
kubectl create secret docker-registry gitea-registry-secret \
  --docker-server=gitea.andor.cloud \
  --docker-username=YOUR_GITEA_USERNAME \
  --docker-password=YOUR_GITEA_PASSWORD \
  --docker-email=YOUR_EMAIL \
  --namespace=ubiqus-dev
```

### 3.2 Deploy Drupal Application

```bash
# Apply Drupal deployment
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: drupal
  namespace: ubiqus-dev
spec:
  replicas: 1
  selector:
    matchLabels:
      app: drupal
  template:
    metadata:
      labels:
        app: drupal
    spec:
      imagePullSecrets:
      - name: gitea-registry-secret
      containers:
      - name: drupal
        image: gitea.andor.cloud/andor/ubiqus.me-docker-image-php/php-8.3-image-dev:1.3
        ports:
        - containerPort: 80
        env:
        - name: PROJECT_NAME
          valueFrom:
            configMapKeyRef:
              name: drupal-config
              key: PROJECT_NAME
        - name: DOMAINS_ALLOWED
          valueFrom:
            configMapKeyRef:
              name: drupal-config
              key: DOMAINS_ALLOWED
        - name: DB_HOST
          valueFrom:
            configMapKeyRef:
              name: drupal-config
              key: DB_HOST
        - name: DB_NAME
          valueFrom:
            configMapKeyRef:
              name: drupal-config
              key: DB_NAME
        - name: DB_USER
          valueFrom:
            configMapKeyRef:
              name: drupal-config
              key: DB_USER
        - name: DB_PASS
          valueFrom:
            secretKeyRef:
              name: drupal-secrets
              key: DB_PASS
        volumeMounts:
        - name: drupal-files
          mountPath: /var/www/html/web/sites/default/files
        livenessProbe:
          httpGet:
            path: /
            port: 80
          initialDelaySeconds: 60
          periodSeconds: 30
        readinessProbe:
          httpGet:
            path: /
            port: 80
          initialDelaySeconds: 30
          periodSeconds: 10
        resources:
          requests:
            memory: "512Mi"
            cpu: "250m"
          limits:
            memory: "1Gi"
            cpu: "500m"
      volumes:
      - name: drupal-files
        persistentVolumeClaim:
          claimName: drupal-files-pvc

---
apiVersion: v1
kind: Service
metadata:
  name: drupal-service
  namespace: ubiqus-dev
spec:
  selector:
    app: drupal
  ports:
  - port: 80
    targetPort: 80
  type: ClusterIP
EOF

# Wait for Drupal to be ready
kubectl wait --for=condition=ready pod -l app=drupal --timeout=300s
```

## Step 4: Build and Deploy React Frontend

### 4.1 Build React Application Locally

```bash
# Navigate to React project
cd /Users/i.alfonso.garcia/Documents/France/Ubiqus/AndOr/ubiqus-development/ubiqus.me-ecard

# Install dependencies and build
npm install
npm run build

# Verify build directory
ls -la build/
```

### 4.2 Create React Docker Image

```bash
# Create Dockerfile for React
cat > Dockerfile.k8s <<EOF
FROM nginx:1.21.3-alpine

# Copy built React files
COPY build /usr/share/nginx/html

# Copy nginx configuration
COPY env/nginx.default.conf /etc/nginx/conf.d/default.conf

# Add health check endpoint
RUN echo 'server { listen 8080; location /health { return 200 "healthy\\n"; add_header Content-Type text/plain; } }' > /etc/nginx/conf.d/health.conf

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
EOF

# Build Docker image
docker build -f Dockerfile.k8s -t ubiqus-ecard:local .

# Load image into k3s (since k3s uses containerd)
docker save ubiqus-ecard:local | sudo k3s ctr images import -
```

### 4.3 Deploy React Frontend

```bash
# Apply React frontend deployment
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: react-nginx-config
  namespace: ubiqus-dev
data:
  nginx.conf: |
    server {
        listen       80;
        server_name  localhost;
        
        gzip on;
        gzip_types text/plain text/css application/json application/javascript text/xml application/xml application/xml+rss text/javascript;
        
        location / {
            root   /usr/share/nginx/html;
            index  index.html index.htm;
            try_files \$uri \$uri/ /index.html;
        }
        
        location /es {
            root   /usr/share/nginx/html;
            index  index.html index.htm;
            try_files \$uri \$uri/ /es/index.html;
        }
        
        location /health {
            return 200 "healthy\\n";
            add_header Content-Type text/plain;
        }
    }

---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: react-frontend
  namespace: ubiqus-dev
spec:
  replicas: 2
  selector:
    matchLabels:
      app: react-frontend
  template:
    metadata:
      labels:
        app: react-frontend
    spec:
      containers:
      - name: react-frontend
        image: ubiqus-ecard:local
        ports:
        - containerPort: 80
        livenessProbe:
          httpGet:
            path: /health
            port: 80
          initialDelaySeconds: 10
          periodSeconds: 30
        readinessProbe:
          httpGet:
            path: /health
            port: 80
          initialDelaySeconds: 5
          periodSeconds: 10
        resources:
          requests:
            memory: "64Mi"
            cpu: "50m"
          limits:
            memory: "128Mi"
            cpu: "100m"

---
apiVersion: v1
kind: Service
metadata:
  name: react-frontend-service
  namespace: ubiqus-dev
spec:
  selector:
    app: react-frontend
  ports:
  - port: 80
    targetPort: 80
  type: ClusterIP
EOF

# Wait for React frontend to be ready
kubectl wait --for=condition=ready pod -l app=react-frontend --timeout=300s
```

## Step 5: Configure Ingress (Native Load Balancing)

### 5.1 Create Ingress Resources

```bash
# Apply ingress configuration
kubectl apply -f - <<EOF
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: ubiqus-ingress
  namespace: ubiqus-dev
  annotations:
    kubernetes.io/ingress.class: traefik
    traefik.ingress.kubernetes.io/router.middlewares: default-headers@kubernetescrd
spec:
  rules:
  # Drupal backend
  - host: ubiqus.127.0.0.1.nip.io
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: drupal-service
            port:
              number: 80
  # React frontend
  - host: ecard.127.0.0.1.nip.io
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: react-frontend-service
            port:
              number: 80
EOF
```

## Step 6: Verify Complete Deployment

### 6.1 Check All Resources

```bash
# Check all pods are running
kubectl get pods

# Check services
kubectl get services

# Check ingress
kubectl get ingress

# Check persistent volumes
kubectl get pv,pvc

# View overall status
kubectl get all
```

### 6.2 Test Applications

```bash
# Test Drupal backend
curl -H "Host: ubiqus.127.0.0.1.nip.io" http://localhost
echo "Testing Drupal: http://ubiqus.127.0.0.1.nip.io"

# Test React frontend
curl -H "Host: ecard.127.0.0.1.nip.io" http://localhost
echo "Testing React: http://ecard.127.0.0.1.nip.io"

# Open in browser
open http://ubiqus.127.0.0.1.nip.io
open http://ecard.127.0.0.1.nip.io
```

## Step 7: Monitor and Debug

### 7.1 View Logs

```bash
# Drupal logs
kubectl logs -f deployment/drupal

# React frontend logs
kubectl logs -f deployment/react-frontend

# MariaDB logs
kubectl logs -f deployment/mariadb

# Traefik logs (ingress controller)
kubectl logs -f deployment/traefik -n kube-system
```

### 7.2 Debug Common Issues

```bash
# Check pod status and events
kubectl describe pod <pod-name>

# Check service endpoints
kubectl get endpoints

# Test internal connectivity
kubectl run debug --image=curlimages/curl -i --tty --rm -- sh
# Inside debug pod:
# curl http://drupal-service
# curl http://react-frontend-service
# nslookup drupal-service
```

## Step 8: Performance and Scaling

### 8.1 Enable Horizontal Pod Autoscaler

```bash
# Enable metrics server (if not already enabled)
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# Create HPA for React frontend
kubectl apply -f - <<EOF
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: react-frontend-hpa
  namespace: ubiqus-dev
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: react-frontend
  minReplicas: 2
  maxReplicas: 5
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
EOF
```

### 8.2 Monitor Resource Usage

```bash
# Check resource usage
kubectl top nodes
kubectl top pods

# Check HPA status
kubectl get hpa
```

## Comparison: FlowLB vs Kubernetes Native Load Balancing

| Feature | FlowLB (Old) | Kubernetes Native (New) |
|---------|--------------|-------------------------|
| **Load Balancer** | nginx-proxy container | Traefik Ingress Controller |
| **SSL Certificates** | acme-companion container | cert-manager (optional) |
| **Service Discovery** | Docker network | Kubernetes DNS |
| **Scaling** | Manual container scaling | Horizontal Pod Autoscaler |
| **Health Checks** | Docker healthcheck | Kubernetes probes |
| **Configuration** | Environment variables | ConfigMaps + Secrets |
| **Networking** | External Docker network | Kubernetes Services |
| **Storage** | Docker volumes | Persistent Volume Claims |
| **Monitoring** | Docker logs | Kubernetes events + logs |

## Benefits Achieved

1. **Native Load Balancing**: Traefik automatically distributes traffic
2. **High Availability**: Multiple replicas with automatic failover
3. **Auto-scaling**: HPA scales based on CPU/memory usage
4. **Health Monitoring**: Built-in liveness and readiness probes
5. **Service Discovery**: Kubernetes DNS resolves service names
6. **Resource Management**: CPU and memory limits prevent resource starvation
7. **Rolling Updates**: Zero-downtime deployments
8. **Configuration Management**: Centralized config via ConfigMaps/Secrets

## Troubleshooting Guide

### Common Issues and Solutions

1. **Image Pull Errors**:
   ```bash
   kubectl describe pod <pod-name>
   # Check imagePullSecrets configuration
   ```

2. **Database Connection Issues**:
   ```bash
   kubectl exec -it deployment/drupal -- mysql -h mariadb-service -u ubiqusmeUser -p
   ```

3. **Ingress Not Working**:
   ```bash
   kubectl describe ingress ubiqus-ingress
   kubectl logs -f deployment/traefik -n kube-system
   ```

4. **Storage Issues**:
   ```bash
   kubectl describe pvc <pvc-name>
   kubectl get storageclass
   ```

## Next Steps

Your local Kubernetes environment is now fully operational! The next phase will cover deploying this same setup to AWS for production use. You can now:

1. Test your applications thoroughly
2. Make configuration adjustments as needed
3. Prepare for production deployment on AWS
4. Set up monitoring and logging solutions

The migration from FlowLB to Kubernetes native load balancing is complete, providing you with a more robust, scalable, and maintainable infrastructure.
