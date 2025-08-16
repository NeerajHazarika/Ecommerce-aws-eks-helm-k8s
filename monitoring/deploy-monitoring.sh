#!/bin/bash

# Monitoring Stack Deployment Script for Online Boutique
# This script deploys Prometheus and Grafana for monitoring

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Default values
NAMESPACE="monitoring"
GRAFANA_PASSWORD="admin123"
PROMETHEUS_RETENTION="15d"
PROMETHEUS_STORAGE="20Gi"

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    if ! command_exists kubectl; then
        print_error "kubectl is not installed or not in PATH"
        exit 1
    fi
    
    if ! command_exists helm; then
        print_error "helm is not installed or not in PATH"
        exit 1
    fi
    
    if ! kubectl cluster-info >/dev/null 2>&1; then
        print_error "Cannot connect to Kubernetes cluster"
        exit 1
    fi
    
    print_status "Prerequisites check passed!"
}

# Add Helm repositories
add_helm_repos() {
    print_status "Adding Helm repositories..."
    
    helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
    helm repo add grafana https://grafana.github.io/helm-charts
    helm repo update
    
    print_status "Helm repositories added successfully!"
}

# Create monitoring namespace
create_namespace() {
    print_status "Creating monitoring namespace..."
    
    if kubectl get namespace $NAMESPACE >/dev/null 2>&1; then
        print_warning "Namespace $NAMESPACE already exists"
    else
        kubectl create namespace $NAMESPACE
        print_status "Namespace $NAMESPACE created!"
    fi
}

# Deploy Prometheus and Grafana stack
deploy_monitoring_stack() {
    print_status "Deploying Prometheus and Grafana stack..."
    
    helm upgrade --install prometheus prometheus-community/kube-prometheus-stack \
        --namespace $NAMESPACE \
        --set prometheus.prometheusSpec.serviceMonitorSelectorNilUsesHelmValues=false \
        --set prometheus.prometheusSpec.podMonitorSelectorNilUsesHelmValues=false \
        --set prometheus.prometheusSpec.retention=$PROMETHEUS_RETENTION \
        --set prometheus.prometheusSpec.storageSpec.volumeClaimTemplate.spec.resources.requests.storage=$PROMETHEUS_STORAGE \
        --set grafana.adminPassword=$GRAFANA_PASSWORD \
        --set grafana.service.type=LoadBalancer \
        --set grafana.persistence.enabled=true \
        --set grafana.persistence.size=10Gi \
        --wait
    
    print_status "Monitoring stack deployed successfully!"
}

# Wait for pods to be ready
wait_for_pods() {
    print_status "Waiting for pods to be ready..."
    
    kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=prometheus -n $NAMESPACE --timeout=300s
    kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=grafana -n $NAMESPACE --timeout=300s
    
    print_status "All pods are ready!"
}

# Display access information
display_access_info() {
    print_status "Deployment completed! Access information:"
    echo
    echo "=== PROMETHEUS ==="
    echo "Port forward: kubectl port-forward -n $NAMESPACE svc/prometheus-kube-prometheus-prometheus 9090:9090"
    echo "URL: http://localhost:9090"
    echo
    
    echo "=== GRAFANA ==="
    echo "Getting external IP (if LoadBalancer)..."
    GRAFANA_IP=$(kubectl get svc -n $NAMESPACE prometheus-grafana -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "")
    
    if [ -n "$GRAFANA_IP" ]; then
        echo "External URL: http://$GRAFANA_IP"
    else
        echo "Port forward: kubectl port-forward -n $NAMESPACE svc/prometheus-grafana 3000:80"
        echo "URL: http://localhost:3000"
    fi
    
    echo "Username: admin"
    echo "Password: $GRAFANA_PASSWORD"
    echo
    
    echo "=== USEFUL COMMANDS ==="
    echo "View all monitoring resources: kubectl get all -n $NAMESPACE"
    echo "Check Prometheus targets: kubectl port-forward -n $NAMESPACE svc/prometheus-kube-prometheus-prometheus 9090:9090"
    echo "Get Grafana admin password: kubectl get secret -n $NAMESPACE prometheus-grafana -o jsonpath='{.data.admin-password}' | base64 --decode"
}

# Cleanup function
cleanup() {
    print_status "Cleaning up monitoring stack..."
    
    helm uninstall prometheus -n $NAMESPACE 2>/dev/null || true
    kubectl delete namespace $NAMESPACE 2>/dev/null || true
    
    print_status "Cleanup completed!"
}

# Help function
show_help() {
    echo "Usage: $0 [OPTIONS] COMMAND"
    echo
    echo "Commands:"
    echo "  deploy    Deploy the monitoring stack"
    echo "  cleanup   Remove the monitoring stack"
    echo "  help      Show this help message"
    echo
    echo "Options:"
    echo "  --namespace NAME       Kubernetes namespace (default: monitoring)"
    echo "  --grafana-password PWD Grafana admin password (default: admin123)"
    echo "  --retention PERIOD     Prometheus retention period (default: 15d)"
    echo "  --storage SIZE         Prometheus storage size (default: 20Gi)"
    echo
    echo "Examples:"
    echo "  $0 deploy"
    echo "  $0 --namespace monitoring-prod --grafana-password mypassword deploy"
    echo "  $0 cleanup"
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --namespace)
            NAMESPACE="$2"
            shift 2
            ;;
        --grafana-password)
            GRAFANA_PASSWORD="$2"
            shift 2
            ;;
        --retention)
            PROMETHEUS_RETENTION="$2"
            shift 2
            ;;
        --storage)
            PROMETHEUS_STORAGE="$2"
            shift 2
            ;;
        deploy)
            COMMAND="deploy"
            shift
            ;;
        cleanup)
            COMMAND="cleanup"
            shift
            ;;
        help|--help|-h)
            show_help
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
done

# Main execution
case ${COMMAND:-deploy} in
    deploy)
        check_prerequisites
        add_helm_repos
        create_namespace
        deploy_monitoring_stack
        wait_for_pods
        display_access_info
        ;;
    cleanup)
        cleanup
        ;;
    *)
        print_error "Invalid command: $COMMAND"
        show_help
        exit 1
        ;;
esac
