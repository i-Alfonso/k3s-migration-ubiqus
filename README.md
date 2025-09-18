# Kubernetes Migration Plan: From FlowLB to k3s

## Project Overview

This document provides a comprehensive migration plan to move your current Docker Compose setup with FlowLB load balancer to Kubernetes (k3s) with native load balancing capabilities.

### Current Architecture
- **Backend**: Drupal 11.1 with PHP 8.3 and MariaDB
- **Frontend**: React 18.3.1 e-card application served by Nginx
- **Load Balancer**: FlowLB (nginx-proxy + acme-companion)
- **Network**: External "service-tier" Docker network

### Target Architecture
- **Orchestration**: k3s (lightweight Kubernetes)
- **Load Balancing**: Kubernetes Ingress with Traefik (k3s default)
- **SSL/TLS**: cert-manager for automatic certificate management
- **Service Discovery**: Kubernetes native Services and DNS

## Migration Phases

### Phase 1: Local k3s Setup
1. Install and configure k3s locally
2. Set up cert-manager for SSL certificates
3. Configure local DNS for development

### Phase 2: Application Containerization
1. Prepare Kubernetes manifests for Drupal backend
2. Prepare Kubernetes manifests for React frontend
3. Configure persistent storage for database and files

### Phase 3: Local Deployment
1. Deploy applications to local k3s cluster
2. Configure Ingress for routing
3. Test functionality and performance

### Phase 4: AWS Production Deployment
1. Set up k3s cluster on AWS EC2
2. Configure production-grade storage and networking
3. Deploy applications with production configurations
4. Set up monitoring and logging

## Prerequisites

- Docker and Docker Compose (for building images)
- kubectl (Kubernetes CLI)
- Helm (package manager for Kubernetes)
- Basic understanding of Kubernetes concepts
- AWS CLI (for production deployment)

## Benefits of Migration

1. **Scalability**: Horizontal pod autoscaling
2. **High Availability**: Multi-replica deployments
3. **Resource Efficiency**: Better resource utilization
4. **Service Discovery**: Native Kubernetes DNS
5. **Rolling Updates**: Zero-downtime deployments
6. **Health Checks**: Built-in liveness and readiness probes
7. **Configuration Management**: ConfigMaps and Secrets
8. **Load Balancing**: Native Kubernetes load balancing

## Next Steps

Follow the detailed guides in the subsequent sections for each phase of the migration.
