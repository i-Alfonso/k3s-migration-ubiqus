# Phase 2: Drupal Backend Kubernetes Manifests

## Understanding Your Current Drupal Setup

Your Drupal application uses:
- **Custom Image**: `gitea.andor.cloud/andor/ubiqus.me-docker-image-php/php-8.3-image-dev:1.3`
- **Database**: MariaDB 10.7
- **Volumes**: Drupal files, settings, OAuth keys, and database
- **Network**: Connected to external "service-tier" network

## Kubernetes Components Overview

We'll create these Kubernetes resources:
1. **Secret**: Store sensitive data (database passwords, API keys)
2. **ConfigMap**: Store configuration files and environment variables
3. **PersistentVolume & PersistentVolumeClaim**: For data persistence
4. **Deployment**: Manage Drupal and MariaDB pods
5. **Service**: Internal network access
6. **Ingress**: External HTTP/HTTPS access

## Step 1: Create Image Pull Secret for Gitea

Since your Drupal image is in a private Gitea registry, we need to create a secret for authentication.

### 1.1 Create Docker Registry Secret

```bash
# Create secret for Gitea registry authentication
kubectl create secret docker-registry gitea-registry-secret \
  --docker-server=gitea.andor.cloud \
  --docker-username=alfonso \
  --docker-password=alpega_0899 \
  --docker-email=alfonso.089911@gmail.com \
  --namespace=ubiqus-dev
```

**Note**: Replace the placeholders with your actual Gitea credentials.

### 1.2 Verify Secret Creation

```bash
kubectl get secrets -n ubiqus-dev
kubectl describe secret gitea-registry-secret -n ubiqus-dev
```

## Step 2: Create ConfigMap for Environment Variables

### 2.1 Create ConfigMap YAML

Create file `drupal-configmap.yaml`:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: drupal-config
  namespace: ubiqus-dev
data:
  # Project Configuration
  PROJECT_NAME: "ubiqus"
  DOMAIN: "local"
  DOMAINS_ALLOWED: "ubiqus.127.0.0.1.nip.io"
  SUBDOMAIN: ""
  PROTOCOL: "http"
  
  # Database Configuration
  MARIADB_TAG: "10.7"
  DB_NAME: "ubiqusme"
  DB_USER: "ubiqusmeUser"
  DB_PORT: "3306"
  DB_TYPE: "mysql"
  DB_HOST: "mariadb-service"  # Kubernetes service name
  
  # Drupal Configuration
  DRUPAL_LANGCODE: "en"
  DRUPAL_SITE_NAME: "ubiqus.me"
  DRUPAL_SITE_MAIL: "isaac.gasi@gmail.com"
  DRUPAL_ACCOUNT_NAME: "root"
  DRUPAL_ACCOUNT_MAIL: "isaac.gasi@gmail.com"
  DRUPAL_PROFILE: "standard"
  
  # Environment Configuration
  HASH_ENV: "k8s-local"
  HASH_VERSION: "k8s-local"
  COMPOSER_MEMORY_LIMIT: "-1"
  ROOT: "/var/www/html/web"
  PROJECT_WEBROOT: "web"
  BASE_PATH: "/var/www/html"
  
  # PHP Configuration
  php.ini: |
    memory_limit = 512M
    upload_max_filesize = 100M
    post_max_size = 100M
    max_execution_time = 300
    max_input_vars = 3000
```

### 2.2 Apply ConfigMap

```bash
kubectl apply -f drupal-configmap.yaml
```

## Step 3: Create Secrets for Sensitive Data

### 3.1 Create Secrets YAML

Create file `drupal-secrets.yaml`:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: drupal-secrets
  namespace: ubiqus-dev
type: Opaque
data:
  # Base64 encoded values
  # To encode: echo -n "your-password" | base64
  DB_PASS_ROOT: MHBlbi5zZXNhbTM=  # 0pen.sesam3
  DB_PASS: VWJpcXVzLm1lUGFzc3dvcmQ=  # Ubiqus.mePassword
  DRUPAL_ACCOUNT_PASS: cGFzc3dvcmQ=  # password
```

### 3.2 Apply Secrets

```bash
kubectl apply -f drupal-secrets.yaml
```

**Security Note**: In production, use proper secret management tools like HashiCorp Vault or AWS Secrets Manager.

## Step 4: Create Persistent Storage

### 4.1 Create PersistentVolumeClaims

Create file `drupal-storage.yaml`:

```yaml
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
  storageClassName: local-path  # k3s default storage class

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
```

### 4.2 Apply Storage

```bash
kubectl apply -f drupal-storage.yaml

# Verify PVCs
kubectl get pvc -n ubiqus-dev
```

## Step 5: Create MariaDB Deployment

### 5.1 Create MariaDB Deployment YAML

Create file `mariadb-deployment.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: mariadb
  namespace: ubiqus-dev
  labels:
    app: mariadb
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
        - name: mariadb-config
          mountPath: /etc/mysql/conf.d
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
            - -p$MYSQL_ROOT_PASSWORD
            - -e
            - "SELECT 1"
          initialDelaySeconds: 10
          timeoutSeconds: 5
      volumes:
      - name: database-storage
        persistentVolumeClaim:
          claimName: drupal-database-pvc
      - name: mariadb-config
        emptyDir: {}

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
```

### 5.2 Apply MariaDB Deployment

```bash
kubectl apply -f mariadb-deployment.yaml

# Check deployment status
kubectl get deployments -n ubiqus-dev
kubectl get pods -n ubiqus-dev
```

## Step 6: Create Drupal Deployment

### 6.1 Create Drupal Deployment YAML

Create file `drupal-deployment.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: drupal
  namespace: ubiqus-dev
  labels:
    app: drupal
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
      - name: gitea-registry-secret  # Reference to Gitea registry secret
      containers:
      - name: drupal
        image: gitea.andor.cloud/andor/ubiqus.me-docker-image-php/php-8.3-image-dev:1.3
        ports:
        - containerPort: 80
        env:
        # Environment variables from ConfigMap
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
        - name: DB_PORT
          valueFrom:
            configMapKeyRef:
              name: drupal-config
              key: DB_PORT
        - name: DB_TYPE
          valueFrom:
            configMapKeyRef:
              name: drupal-config
              key: DB_TYPE
        # Sensitive environment variables from Secrets
        - name: DB_PASS
          valueFrom:
            secretKeyRef:
              name: drupal-secrets
              key: DB_PASS
        - name: DRUPAL_ACCOUNT_PASS
          valueFrom:
            secretKeyRef:
              name: drupal-secrets
              key: DRUPAL_ACCOUNT_PASS
        volumeMounts:
        - name: drupal-files
          mountPath: /var/www/html/web/sites/default/files
        - name: drupal-settings
          mountPath: /var/www/html/web/sites/default/settings
        - name: php-config
          mountPath: /usr/local/etc/php/php.ini
          subPath: php.ini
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
      - name: drupal-settings
        persistentVolumeClaim:
          claimName: drupal-settings-pvc
      - name: php-config
        configMap:
          name: drupal-config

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
```

### 6.2 Apply Drupal Deployment

```bash
kubectl apply -f drupal-deployment.yaml

# Check deployment status
kubectl get deployments -n ubiqus-dev
kubectl get pods -n ubiqus-dev
kubectl logs -f deployment/drupal -n ubiqus-dev
```

## Step 7: Create Ingress for External Access

### 7.1 Create Ingress YAML

Create file `drupal-ingress.yaml`:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: drupal-ingress
  namespace: ubiqus-dev
  annotations:
    kubernetes.io/ingress.class: traefik
    traefik.ingress.kubernetes.io/router.middlewares: default-headers@kubernetescrd
spec:
  rules:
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
```

### 7.2 Apply Ingress

```bash
kubectl apply -f drupal-ingress.yaml

# Check ingress status
kubectl get ingress -n ubiqus-dev
```

## Step 8: Test Drupal Deployment

### 8.1 Check All Components

```bash
# Check all resources
kubectl get all -n ubiqus-dev

# Check persistent volumes
kubectl get pv,pvc -n ubiqus-dev

# Check pod logs
kubectl logs -f deployment/drupal -n ubiqus-dev
kubectl logs -f deployment/mariadb -n ubiqus-dev
```

### 8.2 Access Drupal Application

```bash
# Test the application
curl -H "Host: ubiqus.127.0.0.1.nip.io" http://localhost

# Or open in browser
open http://ubiqus.127.0.0.1.nip.io
```

## Troubleshooting Common Issues

### Issue 1: Image Pull Error from Gitea

```bash
# Check if secret is correctly configured
kubectl describe secret gitea-registry-secret -n ubiqus-dev

# Test registry access manually
docker login gitea.andor.cloud
docker pull gitea.andor.cloud/andor/ubiqus.me-docker-image-php/php-8.3-image-dev:1.3
```

### Issue 2: Database Connection Issues

```bash
# Check MariaDB logs
kubectl logs deployment/mariadb -n ubiqus-dev

# Test database connectivity from Drupal pod
kubectl exec -it deployment/drupal -n ubiqus-dev -- mysql -h mariadb-service -u ubiqusmeUser -p
```

### Issue 3: Persistent Volume Issues

```bash
# Check PVC status
kubectl describe pvc drupal-files-pvc -n ubiqus-dev

# Check available storage
kubectl get storageclass
```

## Key Differences from Docker Compose

1. **Image Pull Secrets**: Required for private registries
2. **Service Discovery**: Uses Kubernetes DNS (service-name.namespace.svc.cluster.local)
3. **Configuration Management**: Separated into ConfigMaps and Secrets
4. **Health Checks**: Built-in liveness and readiness probes
5. **Resource Management**: CPU and memory limits/requests
6. **Storage**: Persistent Volume Claims instead of bind mounts

## Next Steps

Once your Drupal backend is running successfully in Kubernetes, proceed to Phase 3 where we'll create the React frontend manifests and configure the complete application stack.
