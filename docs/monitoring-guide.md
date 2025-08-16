# Monitoring with Prometheus and Grafana

This guide explains how to deploy and configure Prometheus and Grafana for monitoring the Online Boutique application on AWS EKS using official Helm charts.

## Overview

This monitoring stack includes:
- **Prometheus**: Metrics collection and storage
- **Grafana**: Visualization and dashboards
- **Alertmanager**: Alert management
- **Node Exporter**: Node-level metrics
- **kube-state-metrics**: Kubernetes cluster state metrics

## Prerequisites

- EKS cluster running Online Boutique application
- `helm` v3.0+ installed and configured
- `kubectl` configured to access your EKS cluster
- At least 4GB of available memory and 20GB storage in your cluster

## Step 1: Add Official Helm Repositories

```bash
# Add Prometheus community Helm repository
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts

# Add Grafana official Helm repository
helm repo add grafana https://grafana.github.io/helm-charts

# Update Helm repositories
helm repo update
```

## Step 2: Create Monitoring Namespace

```bash
# Create dedicated namespace for monitoring
kubectl create namespace monitoring
```

## Step 3: Deploy Prometheus and Grafana

### Option A: Complete Stack (Recommended)

Deploy the complete monitoring stack with one command using kube-prometheus-stack:

```bash
helm install prometheus prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --set prometheus.prometheusSpec.retention=15d \
  --set prometheus.prometheusSpec.storageSpec.volumeClaimTemplate.spec.resources.requests.storage=20Gi \
  --set grafana.adminPassword=admin123 \
  --set grafana.service.type=LoadBalancer \
  --set grafana.persistence.enabled=true \
  --set grafana.persistence.size=10Gi \
  --set prometheus.prometheusSpec.serviceMonitorSelectorNilUsesHelmValues=false
```

### Option B: Separate Installations

If you prefer to install components separately:

#### Install Prometheus
```bash
helm install prometheus prometheus-community/prometheus \
  --namespace monitoring \
  --set server.persistentVolume.size=20Gi \
  --set server.retention=15d \
  --set alertmanager.persistentVolume.size=2Gi \
  --set server.service.type=LoadBalancer
```

#### Install Grafana
```bash
helm install grafana grafana/grafana \
  --namespace monitoring \
  --set adminPassword=admin123 \
  --set service.type=LoadBalancer \
  --set persistence.enabled=true \
  --set persistence.size=10Gi
```

## Step 4: Verify Deployment

```bash
# Check if all pods are running
kubectl get pods -n monitoring

# Check services
kubectl get svc -n monitoring

# Wait for all pods to be ready
kubectl wait --for=condition=ready pod --all -n monitoring --timeout=300s
```

## Step 5: Access Prometheus and Grafana

### Access Prometheus UI

```bash
# Option 1: If using LoadBalancer (for kube-prometheus-stack)
kubectl get svc -n monitoring prometheus-kube-prometheus-prometheus

# Option 2: Port forward to access locally
kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090
```

Then visit: http://localhost:9090

### Access Grafana UI

```bash
# Option 1: Get LoadBalancer external IP/hostname
kubectl get svc -n monitoring prometheus-grafana

# Option 2: Port forward to access locally
kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80
```

Then visit: http://localhost:3000

**Default Grafana Credentials:**
- Username: `admin`
- Password: `admin123` (or retrieve with command below)

```bash
# Get the actual Grafana admin password
kubectl get secret -n monitoring prometheus-grafana \
  -o jsonpath="{.data.admin-password}" | base64 --decode && echo
```

## Step 6: Configure Online Boutique Monitoring

### Add Prometheus Annotations

To monitor Online Boutique services, add these annotations to your deployment manifests:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
spec:
  template:
    metadata:
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "8080"
        prometheus.io/path: "/metrics"
    spec:
      containers:
      - name: server
        # ... rest of container spec
```

### Create ServiceMonitor for Automatic Discovery

Create a ServiceMonitor to automatically discover Online Boutique services:

```bash
# Create servicemonitor.yaml
cat <<EOF > servicemonitor.yaml
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: online-boutique
  namespace: monitoring
  labels:
    app: online-boutique
    release: prometheus
spec:
  selector:
    matchLabels:
      app: online-boutique
  endpoints:
  - port: http
    path: /metrics
    interval: 30s
  namespaceSelector:
    matchNames:
    - default
EOF

# Apply the ServiceMonitor
kubectl apply -f servicemonitor.yaml
```

## Step 7: Import Grafana Dashboards

### Import Pre-built Kubernetes Dashboards

1. Access Grafana UI
2. Navigate to **"+" → Import**
3. Import these popular dashboard IDs:

```
Kubernetes Cluster Monitoring (via Prometheus): 7249
Kubernetes Pod Monitoring: 6336
Node Exporter Full: 1860
Prometheus 2.0 Overview: 3662
Kubernetes Deployment Statefulset Daemonset metrics: 8588
```

### Custom Prometheus Queries for Online Boutique

Use these PromQL queries in Grafana:

```promql
# HTTP Request Rate per Service
sum(rate(http_requests_total[5m])) by (service)

# HTTP Response Time 95th Percentile
histogram_quantile(0.95, sum(rate(http_request_duration_seconds_bucket[5m])) by (le, service))

# HTTP Error Rate
sum(rate(http_requests_total{status=~"5.."}[5m])) by (service) / 
sum(rate(http_requests_total[5m])) by (service)

# Pod CPU Usage
sum(rate(container_cpu_usage_seconds_total{pod=~".*boutique.*"}[5m])) by (pod)

# Pod Memory Usage
sum(container_memory_working_set_bytes{pod=~".*boutique.*"}) by (pod)
```

## Step 8: Set Up Alerting (Optional)

### Create AlertManager Rules

```bash
# Create prometheus-rules.yaml
cat <<EOF > prometheus-rules.yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: online-boutique-alerts
  namespace: monitoring
  labels:
    prometheus: kube-prometheus
    role: alert-rules
spec:
  groups:
  - name: online-boutique.rules
    rules:
    - alert: HighErrorRate
      expr: |
        (
          sum(rate(http_requests_total{status=~"5.."}[5m])) by (service) /
          sum(rate(http_requests_total[5m])) by (service)
        ) > 0.1
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High HTTP error rate"
        description: "{{ \$labels.service }} has error rate above 10%"
    
    - alert: HighResponseTime
      expr: |
        histogram_quantile(0.95,
          sum(rate(http_request_duration_seconds_bucket[5m])) by (le, service)
        ) > 1.0
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High HTTP response time"
        description: "{{ \$labels.service }} 95th percentile response time is above 1s"
EOF

# Apply the alerting rules
kubectl apply -f prometheus-rules.yaml
```

## Useful Commands

```bash
# Check Prometheus configuration
kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090
# Visit http://localhost:9090/config

# View Prometheus targets
# Visit http://localhost:9090/targets

# Check all monitoring resources
kubectl get all -n monitoring

# View Prometheus pod logs
kubectl logs -n monitoring -l app.kubernetes.io/name=prometheus

# View Grafana pod logs
kubectl logs -n monitoring -l app.kubernetes.io/name=grafana

# Check persistent volumes
kubectl get pv,pvc -n monitoring
```

## Troubleshooting

### Common Issues and Solutions

**1. Prometheus not discovering targets:**
- Verify ServiceMonitor labels match Prometheus serviceMonitorSelector
- Check if metrics endpoints are accessible
- Verify network policies allow Prometheus to scrape targets

**2. Grafana showing "No data points":**
- Confirm Prometheus is set as data source in Grafana
- Check if Prometheus is successfully scraping metrics
- Verify the time range in Grafana dashboard

**3. Pods stuck in Pending state:**
- Check if cluster has enough resources: `kubectl describe nodes`
- Verify persistent volume claims: `kubectl get pvc -n monitoring`

**4. External access not working:**
- For AWS EKS LoadBalancer: `kubectl get svc -n monitoring` and check EXTERNAL-IP
- Security groups must allow traffic on service ports
- Use port-forward as alternative: shown in access commands above

## Cleanup

To remove the monitoring stack:

```bash
# Remove Prometheus stack (if using kube-prometheus-stack)
helm uninstall prometheus -n monitoring

# Remove Grafana (if installed separately)
helm uninstall grafana -n monitoring

# Remove ServiceMonitor and PrometheusRules
kubectl delete servicemonitor online-boutique -n monitoring
kubectl delete prometheusrule online-boutique-alerts -n monitoring

# Remove monitoring namespace (this will delete all PVCs)
kubectl delete namespace monitoring
```

## Next Steps

- Configure AlertManager with Slack/email notifications
- Set up long-term storage with AWS S3 for Prometheus
- Implement custom business metrics in Online Boutique services
- Add log aggregation with ELK stack or Fluent Bit + CloudWatch
- Set up distributed tracing with Jaeger or AWS X-Ray
