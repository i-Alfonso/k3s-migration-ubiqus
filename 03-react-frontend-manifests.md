# Phase 3: React Frontend Kubernetes Manifests

## Understanding Your Current React Setup

Your React e-card application:
- **Technology**: React 18.3.1 with Create React App
- **Build Process**: Creates static files in `/build` directory
- **Web Server**: Nginx 1.21.3-alpine serves static files
- **Domain**: `ecard.ubiqus.me`
- **Features**: Multi-language support (ES), 404 error handling

## Kubernetes Strategy for React Frontend

Since React builds to static files, we'll use:
1. **Init Container**: Build the React application
2. **Main Container**: Nginx serves the built static files
3. **ConfigMap**: Store Nginx configuration
4. **Service**: Internal cluster access
5. **Ingress**: External HTTP/HTTPS access

## Step 1: Create React Build ConfigMap

### 1.1 Create Nginx Configuration

Create file `react-nginx-config.yaml`:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: react-nginx-config
  namespace: ubiqus-dev
data:
  nginx.conf: |
    server {
        listen       80;
        listen  [::]:80;
        server_name  localhost;
        
        # Gzip compression
        gzip on;
        gzip_vary on;
        gzip_min_length 1024;
        gzip_types text/plain text/css text/xml text/javascript application/javascript application/xml+rss application/json;
        
        # Security headers
        add_header X-Frame-Options "SAMEORIGIN" always;
        add_header X-Content-Type-Options "nosniff" always;
        add_header X-XSS-Protection "1; mode=block" always;
        
        # Main location for React app
        location / {
            root   /usr/share/nginx/html;
            index  index.html index.htm;
            try_files $uri $uri/ /index.html;
            
            # Cache static assets
            location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg|woff|woff2|ttf|eot)$ {
                expires 1y;
                add_header Cache-Control "public, immutable";
            }
        }
        
        # Spanish language support
        location /es {
            root   /usr/share/nginx/html;
            index  index.html index.htm;
            try_files $uri $uri/ /es/index.html;
            error_page 404 /es/404;
        }
        
        # Health check endpoint
        location /health {
            access_log off;
            return 200 "healthy\n";
            add_header Content-Type text/plain;
        }
        
        # Error pages
        error_page   500 502 503 504  /50x.html;
        location = /50x.html {
            root   /usr/share/nginx/html;
        }
    }
```

### 1.2 Apply Nginx Configuration

```bash
kubectl apply -f react-nginx-config.yaml
```

## Step 2: Create React Build Script ConfigMap

### 2.1 Create Build Script

Create file `react-build-config.yaml`:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: react-build-config
  namespace: ubiqus-dev
data:
  build.sh: |
    #!/bin/bash
    set -e
    
    echo "Starting React build process..."
    
    # Install dependencies
    echo "Installing dependencies..."
    npm ci --only=production --silent
    
    # Build the application
    echo "Building React application..."
    export NODE_OPTIONS=--max-old-space-size=1400
    npm run build
    
    # Copy additional files
    echo "Copying additional files..."
    if [ -f "src/robots.txt" ]; then
        cp src/robots.txt build/robots.txt
    fi
    
    # List build contents for verification
    echo "Build contents:"
    ls -la build/
    
    # Copy build files to shared volume
    echo "Copying build files to shared volume..."
    cp -r build/* /shared/html/
    
    echo "Build process completed successfully!"
```

### 2.2 Apply Build Configuration

```bash
kubectl apply -f react-build-config.yaml
```

## Step 3: Create React Deployment with Init Container

### 3.1 Create React Deployment YAML

Create file `react-deployment.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: react-frontend
  namespace: ubiqus-dev
  labels:
    app: react-frontend
spec:
  replicas: 2  # Multiple replicas for high availability
  selector:
    matchLabels:
      app: react-frontend
  template:
    metadata:
      labels:
        app: react-frontend
    spec:
      initContainers:
      # Init container to build React application
      - name: react-builder
        image: node:18-alpine
        workingDir: /app
        command: ["/bin/sh"]
        args: ["/scripts/build.sh"]
        volumeMounts:
        - name: source-code
          mountPath: /app
        - name: build-output
          mountPath: /shared/html
        - name: build-script
          mountPath: /scripts
        env:
        - name: NODE_ENV
          value: "production"
        - name: GENERATE_SOURCEMAP
          value: "false"
        resources:
          requests:
            memory: "512Mi"
            cpu: "250m"
          limits:
            memory: "1Gi"
            cpu: "500m"
      containers:
      # Main container serving static files with Nginx
      - name: nginx
        image: nginx:1.21.3-alpine
        ports:
        - containerPort: 80
        volumeMounts:
        - name: build-output
          mountPath: /usr/share/nginx/html
        - name: nginx-config
          mountPath: /etc/nginx/conf.d/default.conf
          subPath: nginx.conf
        livenessProbe:
          httpGet:
            path: /health
            port: 80
          initialDelaySeconds: 30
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
      volumes:
      # Empty directory shared between init container and main container
      - name: build-output
        emptyDir: {}
      # ConfigMap containing the build script
      - name: build-script
        configMap:
          name: react-build-config
          defaultMode: 0755
      # ConfigMap containing Nginx configuration
      - name: nginx-config
        configMap:
          name: react-nginx-config
      # Git repository or source code volume (you'll need to adapt this)
      - name: source-code
        emptyDir: {}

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
```

## Step 4: Alternative Approach - Pre-built Image

Since building in init containers can be complex, here's an alternative approach using a pre-built image:

### 4.1 Create Dockerfile for React (to be built separately)

Create file `react-dockerfile-example`:

```dockerfile
# Build stage
FROM node:18-alpine as builder
WORKDIR /app
COPY package*.json ./
RUN npm ci --only=production --silent
COPY . .
RUN export NODE_OPTIONS=--max-old-space-size=1400 && npm run build

# Production stage
FROM nginx:1.21.3-alpine
COPY --from=builder /app/build /usr/share/nginx/html
COPY env/nginx.default.conf /etc/nginx/conf.d/default.conf

# Add health check
RUN echo 'server { listen 80; location /health { return 200 "healthy\n"; add_header Content-Type text/plain; } }' > /etc/nginx/conf.d/health.conf

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
```

### 4.2 Simplified React Deployment (using pre-built image)

Create file `react-deployment-simple.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: react-frontend
  namespace: ubiqus-dev
  labels:
    app: react-frontend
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
        image: your-registry/ubiqus-ecard:latest  # Replace with your built image
        ports:
        - containerPort: 80
        volumeMounts:
        - name: nginx-config
          mountPath: /etc/nginx/conf.d/default.conf
          subPath: nginx.conf
        livenessProbe:
          httpGet:
            path: /health
            port: 80
          initialDelaySeconds: 30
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
      volumes:
      - name: nginx-config
        configMap:
          name: react-nginx-config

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
```

## Step 5: Create Ingress for React Frontend

### 5.1 Create React Ingress YAML

Create file `react-ingress.yaml`:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: react-frontend-ingress
  namespace: ubiqus-dev
  annotations:
    kubernetes.io/ingress.class: traefik
    traefik.ingress.kubernetes.io/router.middlewares: default-headers@kubernetescrd
    # Enable gzip compression
    traefik.ingress.kubernetes.io/router.middlewares: gzip@kubernetescrd
spec:
  rules:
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
```

### 5.2 Apply React Ingress

```bash
kubectl apply -f react-ingress.yaml
```

## Step 6: Build and Deploy React Application

### 6.1 Option A: Build Image Locally

```bash
# Navigate to React project directory
cd /Users/i.alfonso.garcia/Documents/France/Ubiqus/AndOr/ubiqus-development/ubiqus.me-ecard

# Build Docker image
docker build -t ubiqus-ecard:latest .

# Tag for local registry (if using one)
docker tag ubiqus-ecard:latest localhost:5000/ubiqus-ecard:latest

# Push to registry (if using one)
docker push localhost:5000/ubiqus-ecard:latest
```

### 6.2 Option B: Use Init Container Approach

```bash
# First, you need to get your source code into the cluster
# This could be done via:
# 1. Git clone in init container
# 2. ConfigMap with source code (for small projects)
# 3. Persistent volume with source code

# Apply the deployment with init container
kubectl apply -f react-deployment.yaml
```

### 6.3 Deploy React Application

```bash
# Apply all React manifests
kubectl apply -f react-nginx-config.yaml
kubectl apply -f react-deployment-simple.yaml  # or react-deployment.yaml
kubectl apply -f react-ingress.yaml

# Check deployment status
kubectl get deployments -n ubiqus-dev
kubectl get pods -n ubiqus-dev
kubectl get services -n ubiqus-dev
kubectl get ingress -n ubiqus-dev
```

## Step 7: Test React Frontend

### 7.1 Check Application Status

```bash
# Check pod logs
kubectl logs -f deployment/react-frontend -n ubiqus-dev

# Check service endpoints
kubectl get endpoints -n ubiqus-dev

# Test service internally
kubectl run test-pod --image=curlimages/curl -i --tty --rm -- sh
# Inside the pod:
curl http://react-frontend-service.ubiqus-dev.svc.cluster.local
```

### 7.2 Access React Application

```bash
# Test the application
curl -H "Host: ecard.127.0.0.1.nip.io" http://localhost

# Or open in browser
open http://ecard.127.0.0.1.nip.io
```

## Step 8: Configure Communication Between Frontend and Backend

### 8.1 Update React Environment Variables

If your React app needs to communicate with the Drupal backend, create a ConfigMap for environment variables:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: react-env-config
  namespace: ubiqus-dev
data:
  REACT_APP_API_URL: "http://ubiqus.127.0.0.1.nip.io"
  REACT_APP_GRAPHQL_ENDPOINT: "http://ubiqus.127.0.0.1.nip.io/graphql"
  REACT_APP_ENVIRONMENT: "k8s-local"
```

### 8.2 Update Deployment to Use Environment Variables

Add to your React deployment:

```yaml
env:
- name: REACT_APP_API_URL
  valueFrom:
    configMapKeyRef:
      name: react-env-config
      key: REACT_APP_API_URL
```

## Troubleshooting Common Issues

### Issue 1: Build Failures in Init Container

```bash
# Check init container logs
kubectl logs <pod-name> -c react-builder -n ubiqus-dev

# Common issues:
# - Memory limits too low
# - Missing dependencies
# - Network connectivity issues
```

### Issue 2: Nginx Configuration Issues

```bash
# Check nginx configuration
kubectl exec deployment/react-frontend -n ubiqus-dev -- nginx -t

# Check nginx logs
kubectl logs deployment/react-frontend -n ubiqus-dev
```

### Issue 3: Static Files Not Loading

```bash
# Check if files are in the correct location
kubectl exec deployment/react-frontend -n ubiqus-dev -- ls -la /usr/share/nginx/html

# Check nginx access logs
kubectl logs deployment/react-frontend -n ubiqus-dev
```

## Performance Optimizations

### 8.1 Enable Horizontal Pod Autoscaler

```yaml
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
  maxReplicas: 10
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
```

### 8.2 Configure Resource Quotas

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: react-frontend-quota
  namespace: ubiqus-dev
spec:
  hard:
    requests.cpu: "1"
    requests.memory: 1Gi
    limits.cpu: "2"
    limits.memory: 2Gi
    persistentvolumeclaims: "0"  # React doesn't need persistent storage
```

## Key Differences from Docker Compose

1. **Build Process**: Handled by init containers or pre-built images
2. **Static File Serving**: Nginx configuration via ConfigMaps
3. **Scaling**: Multiple replicas with load balancing
4. **Health Checks**: Built-in liveness and readiness probes
5. **Resource Management**: CPU and memory limits/requests
6. **Configuration**: Environment variables via ConfigMaps

## Next Steps

With both Drupal backend and React frontend deployed, proceed to Phase 4 where we'll configure the complete local development environment and test the full application stack.
