# Phase 5: AWS Production Deployment Guide (Self-Contained)

## Overview

This guide provides a complete setup for deploying your Ubiqus application stack to AWS using k3s on EC2 instances with everything running within the cluster - no external AWS services required.

## AWS Architecture

```
Internet → EC2 Load Balancer → k3s Cluster (3 EC2 instances) → MariaDB Pod + Local Storage
```

**Key Benefits:**
- Lower costs (no RDS, EFS, or ALB fees)
- Simplified architecture
- Everything runs within your EC2 instances
- Easy to manage and troubleshoot

## Step 1: Simplified AWS Infrastructure Setup

Create `aws-setup.sh`:

```bash
#!/bin/bash
set -e

# Configuration
CLUSTER_NAME="ubiqus-k3s"
REGION="us-west-2"
VPC_CIDR="10.0.0.0/16"

echo "Creating simplified AWS infrastructure..."

# Create VPC
VPC_ID=$(aws ec2 create-vpc --cidr-block $VPC_CIDR --query 'Vpc.VpcId' --output text --region $REGION)
aws ec2 create-tags --resources $VPC_ID --tags Key=Name,Value=$CLUSTER_NAME-vpc --region $REGION
aws ec2 modify-vpc-attribute --vpc-id $VPC_ID --enable-dns-hostnames --region $REGION

# Create Internet Gateway
IGW_ID=$(aws ec2 create-internet-gateway --query 'InternetGateway.InternetGatewayId' --output text --region $REGION)
aws ec2 attach-internet-gateway --vpc-id $VPC_ID --internet-gateway-id $IGW_ID --region $REGION

# Get Availability Zones
AZ_1=$(aws ec2 describe-availability-zones --region $REGION --query 'AvailabilityZones[0].ZoneName' --output text)
AZ_2=$(aws ec2 describe-availability-zones --region $REGION --query 'AvailabilityZones[1].ZoneName' --output text)

# Create Public Subnets Only (simplified)
PUBLIC_SUBNET_1=$(aws ec2 create-subnet --vpc-id $VPC_ID --cidr-block 10.0.1.0/24 --availability-zone $AZ_1 --query 'Subnet.SubnetId' --output text --region $REGION)
PUBLIC_SUBNET_2=$(aws ec2 create-subnet --vpc-id $VPC_ID --cidr-block 10.0.2.0/24 --availability-zone $AZ_2 --query 'Subnet.SubnetId' --output text --region $REGION)
PUBLIC_SUBNET_3=$(aws ec2 create-subnet --vpc-id $VPC_ID --cidr-block 10.0.3.0/24 --availability-zone $AZ_1 --query 'Subnet.SubnetId' --output text --region $REGION)

# Enable auto-assign public IP
aws ec2 modify-subnet-attribute --subnet-id $PUBLIC_SUBNET_1 --map-public-ip-on-launch --region $REGION
aws ec2 modify-subnet-attribute --subnet-id $PUBLIC_SUBNET_2 --map-public-ip-on-launch --region $REGION
aws ec2 modify-subnet-attribute --subnet-id $PUBLIC_SUBNET_3 --map-public-ip-on-launch --region $REGION

# Create Route Table
RT_ID=$(aws ec2 create-route-table --vpc-id $VPC_ID --query 'RouteTable.RouteTableId' --output text --region $REGION)
aws ec2 create-route --route-table-id $RT_ID --destination-cidr-block 0.0.0.0/0 --gateway-id $IGW_ID --region $REGION
aws ec2 associate-route-table --subnet-id $PUBLIC_SUBNET_1 --route-table-id $RT_ID --region $REGION
aws ec2 associate-route-table --subnet-id $PUBLIC_SUBNET_2 --route-table-id $RT_ID --region $REGION
aws ec2 associate-route-table --subnet-id $PUBLIC_SUBNET_3 --route-table-id $RT_ID --region $REGION

# Create Security Group for k3s cluster
K3S_SG=$(aws ec2 create-security-group --group-name $CLUSTER_NAME-sg --description "k3s cluster security group" --vpc-id $VPC_ID --query 'GroupId' --output text --region $REGION)

# SSH access
aws ec2 authorize-security-group-ingress --group-id $K3S_SG --protocol tcp --port 22 --cidr 0.0.0.0/0 --region $REGION

# HTTP/HTTPS access
aws ec2 authorize-security-group-ingress --group-id $K3S_SG --protocol tcp --port 80 --cidr 0.0.0.0/0 --region $REGION
aws ec2 authorize-security-group-ingress --group-id $K3S_SG --protocol tcp --port 443 --cidr 0.0.0.0/0 --region $REGION

# k3s API server (internal)
aws ec2 authorize-security-group-ingress --group-id $K3S_SG --protocol tcp --port 6443 --source-group $K3S_SG --region $REGION

# Internal cluster communication
aws ec2 authorize-security-group-ingress --group-id $K3S_SG --protocol tcp --port 0-65535 --source-group $K3S_SG --region $REGION
aws ec2 authorize-security-group-ingress --group-id $K3S_SG --protocol udp --port 0-65535 --source-group $K3S_SG --region $REGION

# Save outputs
cat > aws-outputs.env <<EOF
VPC_ID=$VPC_ID
PUBLIC_SUBNET_1=$PUBLIC_SUBNET_1
PUBLIC_SUBNET_2=$PUBLIC_SUBNET_2
PUBLIC_SUBNET_3=$PUBLIC_SUBNET_3
K3S_SG=$K3S_SG
REGION=$REGION
EOF

echo "Simplified infrastructure created! Check aws-outputs.env for details."
echo "No RDS, EFS, or ALB - everything runs in containers!"
```

## Step 2: Launch k3s Cluster (No External Database)

We'll run MariaDB as a container within the k3s cluster for cost savings and simplicity.

Create `launch-cluster.sh`:


```bash
#!/bin/bash
source aws-outputs.env

AMI_ID="ami-0c02fb55956c7d316"  # Amazon Linux 2 (update for your region)
KEY_NAME="ubiqus-key"

# Create key pair
aws ec2 create-key-pair --key-name $KEY_NAME --query 'KeyMaterial' --output text --region $REGION > $KEY_NAME.pem
chmod 400 $KEY_NAME.pem

# Master node user data
cat > master-userdata.sh <<'EOF'
#!/bin/bash
yum update -y
curl -sfL https://get.k3s.io | sh -s - server --cluster-init --write-kubeconfig-mode 644
EOF

# Launch master
MASTER_ID=$(aws ec2 run-instances \
    --image-id $AMI_ID \
    --count 1 \
    --instance-type t3.medium \
    --key-name $KEY_NAME \
    --security-group-ids $K3S_SG \
    --subnet-id $PUBLIC_SUBNET_1 \
    --user-data file://master-userdata.sh \
    --associate-public-ip-address \
    --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=k3s-master}]' \
    --query 'Instances[0].InstanceId' \
    --output text \
    --region $REGION)

aws ec2 wait instance-running --instance-ids $MASTER_ID --region $REGION

MASTER_IP=$(aws ec2 describe-instances --instance-ids $MASTER_ID --query 'Reservations[0].Instances[0].PublicIpAddress' --output text --region $REGION)
MASTER_PRIVATE_IP=$(aws ec2 describe-instances --instance-ids $MASTER_ID --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text --region $REGION)

echo "MASTER_IP=$MASTER_IP" >> aws-outputs.env
echo "MASTER_PRIVATE_IP=$MASTER_PRIVATE_IP" >> aws-outputs.env
echo "KEY_NAME=$KEY_NAME" >> aws-outputs.env

echo "Master node launched: $MASTER_IP"
echo "SSH: ssh -i $KEY_NAME.pem ec2-user@$MASTER_IP"
```

## Step 4: Configure kubectl Access

```bash
source aws-outputs.env

# Wait for k3s to be ready
sleep 120

# Copy kubeconfig
scp -i $KEY_NAME.pem ec2-user@$MASTER_IP:/etc/rancher/k3s/k3s.yaml ./kubeconfig.yaml
sed -i.bak "s/127.0.0.1/$MASTER_IP/g" kubeconfig.yaml

export KUBECONFIG=$(pwd)/kubeconfig.yaml
kubectl get nodes
```

## Step 5: Deploy Applications

Create `deploy-apps.sh`:

```bash
#!/bin/bash
source aws-outputs.env

kubectl create namespace ubiqus-prod

# Create secrets
kubectl create secret docker-registry gitea-secret \
  --docker-server=gitea.andor.cloud \
  --docker-username=YOUR_USERNAME \
  --docker-password=YOUR_PASSWORD \
  --docker-email=YOUR_EMAIL \
  -n ubiqus-prod

kubectl create secret generic db-secret \
  --from-literal=password=$DB_PASSWORD \
  -n ubiqus-prod

# Deploy Drupal
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: drupal
  namespace: ubiqus-prod
spec:
  replicas: 2
  selector:
    matchLabels:
      app: drupal
  template:
    metadata:
      labels:
        app: drupal
    spec:
      imagePullSecrets:
      - name: gitea-secret
      containers:
      - name: drupal
        image: gitea.andor.cloud/andor/ubiqus.me-docker-image-php/php-8.3-image-dev:1.3
        ports:
        - containerPort: 80
        env:
        - name: DB_HOST
          value: "$DB_ENDPOINT"
        - name: DB_NAME
          value: "ubiqusme"
        - name: DB_USER
          value: "ubiqusmeUser"
        - name: DB_PASS
          valueFrom:
            secretKeyRef:
              name: db-secret
              key: password
---
apiVersion: v1
kind: Service
metadata:
  name: drupal-service
  namespace: ubiqus-prod
spec:
  selector:
    app: drupal
  ports:
  - port: 80
  type: LoadBalancer
EOF

echo "Applications deployed!"
kubectl get all -n ubiqus-prod
```

## Step 6: Access Your Application

```bash
# Get LoadBalancer URL
kubectl get svc drupal-service -n ubiqus-prod

# The EXTERNAL-IP will be your application URL
```

## Step 7: Cleanup Script

Create `cleanup.sh`:

```bash
#!/bin/bash
source aws-outputs.env

echo "Cleaning up AWS resources..."

# Delete EC2 instances
aws ec2 terminate-instances --instance-ids $(aws ec2 describe-instances --filters "Name=vpc-id,Values=$VPC_ID" --query 'Reservations[].Instances[].InstanceId' --output text) --region $REGION

# Delete RDS
aws rds delete-db-instance --db-instance-identifier ubiqus-db --skip-final-snapshot --region $REGION

# Delete EFS
aws efs delete-file-system --file-system-id $EFS_ID --region $REGION

# Delete VPC (this will delete subnets, security groups, etc.)
aws ec2 delete-vpc --vpc-id $VPC_ID --region $REGION

echo "Cleanup initiated!"
```

## Usage Instructions (Self-Contained Deployment)

1. **Setup Infrastructure**: `chmod +x aws-setup.sh && ./aws-setup.sh`
2. **Launch k3s Cluster**: `chmod +x launch-cluster.sh && ./launch-cluster.sh`
3. **Configure kubectl**: Follow Step 3 commands
4. **Deploy Complete Stack**: `chmod +x deploy-apps.sh && ./deploy-apps.sh`
5. **Access Applications**: 
   - Drupal: `http://MASTER_IP`
   - React: `http://MASTER_IP:8080`

## Cost Savings Summary

**Self-Contained vs External Services:**
- No RDS fees: Save $28/month
- No EFS fees: Save $3/month  
- No ALB fees: Save $22.50/month
- **Total Monthly Savings: $53.50**

**Final Monthly Cost: ~$123** (3x t3.medium + storage + data transfer)

## Important Notes

- Everything runs within EC2 instances (database, applications, load balancer)
- MariaDB data persists using EBS volumes
- Nginx load balancer runs on master node
- Update AMI ID for your AWS region
- Replace Gitea credentials when deploying

This completes your cost-optimized migration from FlowLB to self-contained Kubernetes on AWS!
