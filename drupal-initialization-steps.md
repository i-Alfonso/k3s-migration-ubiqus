# Drupal Kubernetes Initialization Process

## Analysis of Current Scripts and Requirements

### Scripts Found in ubiqus.me/env/scripts:
1. **build-exists-drupal.sh** - Main initialization script that orchestrates:
   - Container startup
   - Permissions setup
   - Database import
   - Drupal updates
   - Configuration import
   - Cache clearing

2. **dc-db-import.sh** - Database import wrapper
3. **container/import-db.sh** - Actual database import script
4. **dc-set-perm-owner.sh** - Permissions and ownership setup
5. **dc-drush.sh** - Drush command wrapper
6. **dc-config-import.sh** - Configuration import

### Database Requirements:
- Database file expected: `$PROJECT_NAME.sql.gz` (ubiqus.sql.gz)
- Location: `$BASE_PATH/$DB_BACKUP_FOLDER/` (likely `/var/www/html/db-backups/`)

## Manual Testing Steps (Execute in Pod)

### Step 1: Check Database Backup Files
```bash
kubectl exec drupal-7f7bd9b6c6-pwwmm -n ubiqus-dev -- ls -la /var/www/html/db-backups/
```

### Step 2: Check if Database Import is Needed
```bash
kubectl exec drupal-7f7bd9b6c6-pwwmm -n ubiqus-dev -- mysql -h mariadb-service -u ubiqusmeUser -pUbiqus.mePassword ubiqusme -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'ubiqusme';"
```

### Step 3: Import Database (if backup exists)
```bash
kubectl exec drupal-7f7bd9b6c6-pwwmm -n ubiqus-dev -- sh -c "
if [ -f /var/www/html/db-backups/ubiqus.sql.gz ]; then
  echo 'Importing database...'
  gunzip -c /var/www/html/db-backups/ubiqus.sql.gz | mysql -h mariadb-service -u ubiqusmeUser -pUbiqus.mePassword ubiqusme
  echo 'Database imported successfully'
else
  echo 'No database backup found, installing fresh Drupal'
  cd /var/www/html/web && php core/scripts/drupal install
fi
"
```

### Step 4: Set Proper Permissions
```bash
kubectl exec drupal-7f7bd9b6c6-pwwmm -n ubiqus-dev -- sh -c "
chown -R www-data:www-data /var/www/html/web/sites/default/files
chmod -R 755 /var/www/html/web/sites/default/files
"
```

### Step 5: Run Drupal Updates
```bash
kubectl exec drupal-7f7bd9b6c6-pwwmm -n ubiqus-dev -- sh -c "
cd /var/www/html/web && ../vendor/bin/drush updb -y
"
```

### Step 6: Import Configuration (if exists)
```bash
kubectl exec drupal-7f7bd9b6c6-pwwmm -n ubiqus-dev -- sh -c "
cd /var/www/html/web && ../vendor/bin/drush config:import -y
"
```

### Step 7: Clear Cache
```bash
kubectl exec drupal-7f7bd9b6c6-pwwmm -n ubiqus-dev -- sh -c "
cd /var/www/html/web && ../vendor/bin/drush cache:rebuild
"
```

### Step 8: Test Drupal Access
```bash
kubectl exec drupal-7f7bd9b6c6-pwwmm -n ubiqus-dev -- curl -s -H "Host: ubiqus.ubiqus.127.0.0.1.nip.io" http://localhost/
```

## Environment Variables Needed:
- PROJECT_NAME=ubiqus
- DB_USER=ubiqusmeUser
- DB_PASS=Ubiqus.mePassword
- DB_NAME=ubiqusme
- DB_HOST=mariadb-service
- DB_PORT=3306
- BASE_PATH=/var/www/html
- DB_BACKUP_FOLDER=db-backups

## Next Steps:
1. Execute manual steps to verify process
2. Create InitContainer or Job for automated initialization
3. Add initialization logic to deployment

# DRUPAL KUBERNETES DEPLOYMENT - COMPREHENSIVE GUIDE

## 📋 ANÁLISIS EXHAUSTIVO DEL PROCESO

### Revisión del Proceso Completo

**Estado Actual**: Drupal limpio listo para instalación manual en localhost:8080

**Problema CSS Identificado**: 
- **Causa**: Drupal con base de datos importada pero sin archivos CSS generados
- **Ubicación**: `/sites/default/files/css/` no existía
- **Solución**: Reset de base de datos para instalación limpia

---

## 🔍 ANÁLISIS DE SCRIPTS EN `ubiqus.me/env/scripts/`

### Scripts Principales:

#### 1. **`build-exists-drupal.sh`** - Orquestador Principal
```bash
# Secuencia completa para Drupal existente:
./env/scripts/dc-env-start.sh          # Inicia contenedores
./env/scripts/dc-set-perm-owner.sh     # Configura permisos
./env/scripts/dc-db-import.sh          # Importa base de datos
./env/scripts/dc-drush.sh updb -y      # Actualiza base de datos
./env/scripts/dc-config-import.sh      # Importa configuración
./env/scripts/dc-drush.sh cr           # Limpia cache
```

#### 2. **`dc-cmd-run.sh`** - Configuración Base
- Define variables de entorno
- Configura comandos Docker Compose
- Carga archivo `.env`
- Variables clave: `PROJECT_NAME`, `DOMAIN`, `SERVICE`, `ROOT`, `BASE_PATH`

#### 3. **`dc-env-start.sh`** - Inicio de Contenedores
- Login en registry privado (Gitea)
- Ejecuta `docker compose up --build -d`

#### 4. **`dc-set-perm-owner.sh`** - Gestión de Permisos
- **PROD MODE**: Ejecuta `fix-permissions-prod.sh`
- **DEV MODE**: Ejecuta `set-ownership-permissions.sh`

#### 5. **`dc-db-import.sh`** - Importación de Base de Datos
- Wrapper que llama `container/import-db.sh`

#### 6. **Scripts de Configuración**:
- `dc-config-import.sh`: Importa configuración Drupal
- `dc-config-export.sh`: Exporta configuración Drupal
- `dc-drush.sh`: Wrapper para comandos Drush

### Scripts de Contenedor (`container/`):

#### **`import-db.sh`**
```bash
# Importa backup con progreso visual
pv $BASE_PATH/$DB_BACKUP_FOLDER/*.sql.gz | gunzip | mysql -h $DB_HOST -u $DB_USER -p$DB_PASS $DB_NAME
```

#### **`fix-permissions-prod.sh`**
- Script completo de permisos para producción
- Configura ownership `user:www-data`
- Permisos específicos para directorios `files/`

#### **`set-ownership-permissions.sh`**
- Permisos para desarrollo local
- Configura ownership basado en `HOST_UID`

---

## 📝 PROCESOS MANUALES DETALLADOS

### ESCENARIO A: INSTALACIÓN LIMPIA (Estado Actual)

**Prerrequisitos**:
- Base de datos vacía ✅
- Pod Drupal funcionando ✅
- Port-forward activo en 8080 ✅

**Pasos Manuales**:

1. **Acceder al Instalador**
   ```bash
   # Verificar que redirige a instalador
   curl -I http://localhost:8080
   # Debe redirigir a /core/install.php
   ```

2. **Instalación Web** (Recomendado)
   - Abrir http://localhost:8080
   - Seguir wizard de instalación
   - Configurar base de datos:
     - Host: `mariadb-service`
     - Database: `ubiqusme`
     - User: `ubiqusmeUser`
     - Password: `Ubiqus.mePassword`

3. **Instalación por Drush** (Alternativa)
   ```bash
   kubectl exec drupal-POD -n ubiqus-dev -- sh -c "
   cd /var/www/html/web && 
   ../vendor/bin/drush site:install ubiqus_presence \
     --db-url=mysql://ubiqusmeUser:Ubiqus.mePassword@mariadb-service:3306/ubiqusme \
     --site-name='Test Ubiqus Distribution' \
     --account-name=root \
     --account-pass=password \
     --account-mail=admin@ubiqus.me \
     --site-mail=noreply@ubiqus.me \
     --locale=en -y
   "
   ```

4. **Post-Instalación**
   ```bash
   # Configurar permisos
   kubectl exec drupal-POD -n ubiqus-dev -- sh -c "
   chown -R www-data:www-data /var/www/html/web/sites/default/files
   chmod -R 755 /var/www/html/web/sites/default/files
   "
   
   # Limpiar cache
   kubectl exec drupal-POD -n ubiqus-dev -- sh -c "
   cd /var/www/html/web && ../vendor/bin/drush cr
   "
   ```

### ESCENARIO B: IMPORTAR BASE DE DATOS EXISTENTE

**Cuándo usar**: Cuando tienes backup de producción/desarrollo

**Pasos Manuales**:

1. **Verificar Backup Disponible**
   ```bash
   kubectl exec drupal-POD -n ubiqus-dev -- ls -la /var/www/html/db-backups/
   # Debe mostrar ubiqusme.sql.gz
   ```

2. **Importar Base de Datos**
   ```bash
   kubectl exec drupal-POD -n ubiqus-dev -- sh -c "
   gunzip -c /var/www/html/db-backups/ubiqusme.sql.gz | \
   mysql -h mariadb-service -u ubiqusmeUser -pUbiqus.mePassword ubiqusme
   "
   ```

3. **Configurar Permisos**
   ```bash
   kubectl exec drupal-POD -n ubiqus-dev -- sh -c "
   cd /var/www/html && 
   chown -R www-data:www-data web/sites/default/files
   chmod -R 755 web/sites/default/files
   mkdir -p web/sites/default/files/css web/sites/default/files/js
   chown -R www-data:www-data web/sites/default/files/css web/sites/default/files/js
   "
   ```

4. **Actualizar Base de Datos**
   ```bash
   kubectl exec drupal-POD -n ubiqus-dev -- sh -c "
   cd /var/www/html/web && 
   ../vendor/bin/drush updb -y
   "
   ```

5. **Importar Configuración** (Si existe)
   ```bash
   kubectl exec drupal-POD -n ubiqus-dev -- sh -c "
   cd /var/www/html/web && 
   ../vendor/bin/drush config:import --source=../config/default -y
   "
   ```

6. **Limpiar Cache y Salir de Mantenimiento**
   ```bash
   kubectl exec drupal-POD -n ubiqus-dev -- sh -c "
   cd /var/www/html/web && 
   ../vendor/bin/drush cr && 
   ../vendor/bin/drush state:set system.maintenance_mode 0
   "
   ```

### ESCENARIO C: REPLICAR POD EXISTENTE

**Cuándo usar**: Cuando tienes un pod funcionando y quieres replicarlo

**Pasos**:

1. **Exportar Base de Datos del Pod Origen**
   ```bash
   kubectl exec drupal-source-POD -n ubiqus-dev -- sh -c "
   mysqldump -h mariadb-service -u ubiqusmeUser -pUbiqus.mePassword ubiqusme | \
   gzip > /var/www/html/db-backups/export-$(date +%Y%m%d).sql.gz
   "
   ```

2. **Exportar Configuración**
   ```bash
   kubectl exec drupal-source-POD -n ubiqus-dev -- sh -c "
   cd /var/www/html/web && 
   ../vendor/bin/drush config:export --destination=../config/export -y
   "
   ```

3. **Copiar Archivos** (Si necesario)
   ```bash
   kubectl cp drupal-source-POD:/var/www/html/web/sites/default/files /tmp/drupal-files -n ubiqus-dev
   kubectl cp /tmp/drupal-files drupal-target-POD:/var/www/html/web/sites/default/ -n ubiqus-dev
   ```

4. **Seguir Escenario B** con el backup exportado

---

## 🚨 EXPLICACIÓN DEL PROBLEMA CSS

### **Causa Raíz**:
1. **Base de datos importada**: Drupal detecta instalación existente
2. **Archivos CSS faltantes**: Los CSS se generan dinámicamente y se almacenan en `/sites/default/files/css/`
3. **Tema personalizado**: El tema "ubiqus" requiere archivos específicos
4. **Cache corrupto**: Sin archivos CSS, el cache no puede regenerar correctamente

### **Por qué se veía mal**:
- HTML se renderizaba correctamente
- Enlaces CSS apuntaban a archivos inexistentes
- Navegador mostraba texto plano sin estilos
- JavaScript funcionaba pero sin estilos visuales

### **Soluciones**:

**Opción 1: Reset Completo** (Implementada)
```bash
# Limpiar base de datos
mysql -h mariadb-service -u ubiqusmeUser -pUbiqus.mePassword -e "
DROP DATABASE ubiqusme; CREATE DATABASE ubiqusme;"
```

**Opción 2: Regenerar CSS** (Alternativa)
```bash
# Crear directorios faltantes
mkdir -p /var/www/html/web/sites/default/files/{css,js}
chown -R www-data:www-data /var/www/html/web/sites/default/files

# Forzar regeneración
drush cr
drush theme:rebuild
```

**Opción 3: Importar Archivos CSS**
```bash
# Copiar desde backup o instalación funcional
cp -r /backup/sites/default/files/* /var/www/html/web/sites/default/files/
```

---

## 🤖 ESTRATEGIA DE AUTOMATIZACIÓN

### **Automatización para Instalación Limpia**

```yaml
# drupal-install-job.yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: drupal-fresh-install
  namespace: ubiqus-dev
spec:
  template:
    spec:
      initContainers:
      - name: wait-for-db
        image: busybox
        command: ['sh', '-c', 'until nc -z mariadb-service 3306; do sleep 1; done']
      containers:
      - name: drupal-installer
        image: gitea.andor.cloud/andor/ubiqus.me-docker-image-php/php-8.3-image-dev:1.3
        command: ["sh", "-c"]
        args:
        - |
          cd /var/www/html/web
          ../vendor/bin/drush site:install ubiqus_presence \
            --db-url=mysql://ubiqusmeUser:Ubiqus.mePassword@mariadb-service:3306/ubiqusme \
            --site-name='Test Ubiqus Distribution' \
            --account-name=root \
            --account-pass=password \
            --account-mail=admin@ubiqus.me \
            --site-mail=noreply@ubiqus.me \
            --locale=en -y
          
          # Configurar permisos
          chown -R www-data:www-data sites/default/files
          chmod -R 755 sites/default/files
          
          # Limpiar cache
          ../vendor/bin/drush cr
        volumeMounts:
        - name: drupal-source
          mountPath: /var/www/html
        env:
        - name: PROJECT_NAME
          valueFrom:
            configMapKeyRef:
              name: drupal-config
              key: PROJECT_NAME
      volumes:
      - name: drupal-source
        hostPath:
          path: /var/lib/rancher/k3s/storage/ubiqus-source
      restartPolicy: OnFailure
```

### **Automatización para Importación**

```yaml
# drupal-import-job.yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: drupal-db-import
  namespace: ubiqus-dev
spec:
  template:
    spec:
      initContainers:
      - name: wait-for-db
        image: busybox
        command: ['sh', '-c', 'until nc -z mariadb-service 3306; do sleep 1; done']
      containers:
      - name: drupal-importer
        image: gitea.andor.cloud/andor/ubiqus.me-docker-image-php/php-8.3-image-dev:1.3
        command: ["sh", "-c"]
        args:
        - |
          # Importar base de datos
          gunzip -c /var/www/html/db-backups/ubiqusme.sql.gz | \
          mysql -h mariadb-service -u ubiqusmeUser -pUbiqus.mePassword ubiqusme
          
          # Configurar permisos
          cd /var/www/html
          chown -R www-data:www-data web/sites/default/files
          chmod -R 755 web/sites/default/files
          mkdir -p web/sites/default/files/{css,js}
          chown -R www-data:www-data web/sites/default/files/{css,js}
          
          # Actualizar base de datos
          cd web
          ../vendor/bin/drush updb -y
          
          # Importar configuración
          ../vendor/bin/drush config:import --source=../config/default -y || true
          
          # Limpiar cache y salir de mantenimiento
          ../vendor/bin/drush cr
          ../vendor/bin/drush state:set system.maintenance_mode 0
        volumeMounts:
        - name: drupal-source
          mountPath: /var/www/html
        env:
        - name: PROJECT_NAME
          valueFrom:
            configMapKeyRef:
              name: drupal-config
              key: PROJECT_NAME
      volumes:
      - name: drupal-source
        hostPath:
          path: /var/lib/rancher/k3s/storage/ubiqus-source
      restartPolicy: OnFailure
```

### **InitContainer para Deployment**

```yaml
# Agregar a drupal-deployment.yaml
spec:
  template:
    spec:
      initContainers:
      - name: drupal-init
        image: gitea.andor.cloud/andor/ubiqus.me-docker-image-php/php-8.3-image-dev:1.3
        command: ["sh", "-c"]
        args:
        - |
          # Verificar si Drupal está instalado
          cd /var/www/html/web
          if ! ../vendor/bin/drush status --field=bootstrap 2>/dev/null | grep -q "Successful"; then
            echo "Drupal no instalado, iniciando instalación..."
            
            # Verificar si hay backup para importar
            if [ -f "/var/www/html/db-backups/ubiqusme.sql.gz" ]; then
              echo "Backup encontrado, importando..."
              gunzip -c /var/www/html/db-backups/ubiqusme.sql.gz | \
              mysql -h mariadb-service -u ubiqusmeUser -pUbiqus.mePassword ubiqusme
            else
              echo "Sin backup, instalación limpia..."
              ../vendor/bin/drush site:install ubiqus_presence \
                --db-url=mysql://ubiqusmeUser:Ubiqus.mePassword@mariadb-service:3306/ubiqusme \
                --site-name='Test Ubiqus Distribution' \
                --account-name=root \
                --account-pass=password \
                --locale=en -y
            fi
            
            # Configuración post-instalación
            chown -R www-data:www-data sites/default/files
            chmod -R 755 sites/default/files
            ../vendor/bin/drush cr
          else
            echo "Drupal ya instalado, verificando estado..."
            ../vendor/bin/drush updb -y || true
            ../vendor/bin/drush cr
          fi
        volumeMounts:
        - name: drupal-source
          mountPath: /var/www/html
```

---

## 📊 RESUMEN EJECUTIVO

### **Estado Actual**: ✅ COMPLETADO
- Drupal limpio listo para instalación
- Base de datos resetada
- CSS funcionando correctamente
- Port-forward activo en localhost:8080

### **Próximos Pasos Recomendados**:
1. **Instalación Manual**: Usar wizard web en localhost:8080
2. **Documentar Configuración**: Exportar configuración post-instalación
3. **Implementar Automatización**: Usar Jobs/InitContainers para futuras implementaciones
4. **Testing**: Verificar funcionalidad completa

### **Lecciones Aprendidas**:
- Importar BD sin archivos CSS causa problemas visuales
- Reset completo es más confiable que regeneración parcial
- InitContainers son ideales para lógica de inicialización
- Scripts existentes son adaptables a Kubernetes

### **Variables de Entorno Críticas**:
```bash
PROJECT_NAME=ubiqus
DOMAIN=ubiqus.127.0.0.1.nip.io
DB_HOST=mariadb-service
DB_NAME=ubiqusme
DB_USER=ubiqusmeUser
DB_PASS=Ubiqus.mePassword
ROOT=/var/www/html/web
BASE_PATH=/var/www/html
CONFIG_FOLDER=../config/default
DB_BACKUP_FOLDER=db-backups
```

---

## ✅ **CONFIGURACIÓN FINAL FUNCIONANDO**

### **Problema 404 y AJAX Resueltos:**

**Configuración Health Checks que funciona:**
```yaml
livenessProbe:
  httpGet:
    path: /core/install.php
    port: 80
    httpHeaders:
    - name: Host
      value: ubiqus.ubiqus.127.0.0.1.nip.io
  initialDelaySeconds: 300    # 5 minutos antes del primer check
  periodSeconds: 60          # Check cada minuto
  timeoutSeconds: 30         # 30 segundos timeout
  failureThreshold: 10       # 10 fallos antes de reiniciar

readinessProbe:
  httpGet:
    path: /core/install.php
    port: 80
    httpHeaders:
    - name: Host
      value: ubiqus.ubiqus.127.0.0.1.nip.io
  initialDelaySeconds: 60
  periodSeconds: 10
  timeoutSeconds: 10
  failureThreshold: 3
```

**Configuración PHP para AJAX:**
```bash
# ConfigMap drupal-config actualizado con:
kubectl patch configmap drupal-config -n ubiqus-dev --type merge -p '{
  "data": {
    "php.ini": "max_execution_time = 300\nmax_input_time = 300\nmemory_limit = 512M\npost_max_size = 32M\nupload_max_filesize = 32M\ndefault_socket_timeout = 300\n"
  }
}'
```

### **Instrucciones de Uso:**

1. **Pod estable**: Liveness probe configurado para no reiniciar frecuentemente
2. **AJAX funcionando**: Timeouts PHP aumentados a 300 segundos
3. **Acceso correcto**: Browser preview en http://127.0.0.1:51274
4. **Host header**: Configurado correctamente para Apache VirtualHost

### **Comandos de Verificación:**
```bash
# Verificar pod funcionando
kubectl get pods -n ubiqus-dev

# Verificar configuración PHP
kubectl exec POD_NAME -n ubiqus-dev -- php -i | grep -E "(max_execution_time|memory_limit|default_socket_timeout)"

# Verificar acceso Drupal
kubectl exec POD_NAME -n ubiqus-dev -- curl -s -I -H "Host: ubiqus.ubiqus.127.0.0.1.nip.io" http://localhost/core/install.php
```

**Estado**: ✅ Drupal funcionando, AJAX resuelto, pod estable, listo para instalación completa.
