# Deploy Online Boutique on Amazon EKS

This guide walks you through deploying the Online Boutique microservices demo on Amazon Elastic Kubernetes Service (EKS) using Terraform.

## Prerequisites

1. **AWS Account** with appropriate permissions
2. **AWS CLI** installed and configured
3. **Terraform** (version >= 1.0)
4. **kubectl** command-line tool
5. **Helm** (version >= 3.0)
6. **eksctl** (optional, for additional EKS management)

## Setup Instructions

### 1. Configure AWS CLI

```bash
# Configure AWS CLI with your credentials
aws configure

# Verify your configuration
aws sts get-caller-identity
```

### 2. Clone and Navigate to the Repository

```bash
git clone https://github.com/GoogleCloudPlatform/microservices-demo.git
cd microservices-demo/terraform-aws
```

### 3. Review and Modify Configuration

Edit the `terraform.tfvars` file to match your requirements:

```bash
# terraform.tfvars
region = "us-west-2"                    # Your preferred AWS region
name = "online-boutique"                # EKS cluster name
environment = "dev"                     # Environment tag
vpc_cidr = "10.0.0.0/16"               # VPC CIDR block
node_instance_types = ["t3.medium"]    # EKS node instance types
node_desired_size = 3                   # Desired number of nodes
create_elasticache = false              # Set to true to use ElastiCache
```

### 4. Deploy Infrastructure

```bash
# Initialize Terraform
terraform init

# Review the deployment plan
terraform plan

# Deploy the infrastructure
terraform apply
```

This will create:
- VPC with public and private subnets
- EKS cluster with managed node groups
- AWS Load Balancer Controller
- All necessary IAM roles and security groups
- Online Boutique application deployed via Kustomize

### 5. Configure kubectl

```bash
# Configure kubectl to connect to your EKS cluster
aws eks update-kubeconfig --region us-west-2 --name online-boutique
```

### 6. Verify Deployment

```bash
# Check that all pods are running
kubectl get pods

# Get the frontend service URL
kubectl get service frontend-external

# If using AWS Load Balancer Controller, get the load balancer URL
kubectl get ingress
```

## Accessing the Application

### Using LoadBalancer Service

If you're using the default configuration, the frontend will be exposed via an AWS Network Load Balancer:

```bash
# Get the external IP/hostname
kubectl get service frontend-external
```

### Using Application Load Balancer (ALB)

For more advanced load balancing features, you can create an ALB Ingress:

```yaml
# alb-ingress.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: frontend-ingress
  annotations:
    kubernetes.io/ingress.class: alb
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/target-type: ip
spec:
  rules:
  - http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: frontend
            port:
              number: 80
```

Apply the ingress:
```bash
kubectl apply -f alb-ingress.yaml
```

## Advanced Configuration

### Enable AWS Cloud Operations

To enable AWS X-Ray tracing and CloudWatch monitoring:

1. **Create IAM role for OpenTelemetry Collector**:

```bash
export CLUSTER_NAME=online-boutique
export AWS_REGION=us-west-2

eksctl create iamserviceaccount \
    --name otel-collector \
    --namespace default \
    --cluster $CLUSTER_NAME \
    --region $AWS_REGION \
    --attach-policy-arn arn:aws:iam::aws:policy/AWSXRayDaemonWriteAccess \
    --attach-policy-arn arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy \
    --approve
```

2. **Update the kustomization to include AWS cloud operations**:

```bash
cd ../kustomize
kustomize edit add component components/aws-cloud-operations
kubectl apply -k .
```

### Enable ElastiCache

To use Amazon ElastiCache instead of in-cluster Redis:

1. **Set `create_elasticache = true` in your `terraform.tfvars`**
2. **Redeploy with Terraform**:

```bash
cd ../terraform-aws
terraform apply
```

3. **Update the ElastiCache configuration**:

```bash
# Get ElastiCache endpoint
ELASTICACHE_ENDPOINT=$(terraform output -raw elasticache_endpoint)

# Update the configuration
cd ../kustomize
sed -i "s/ELASTICACHE_ENDPOINT_PLACEHOLDER/${ELASTICACHE_ENDPOINT}/g" \
    components/elasticache/elasticache-config.yaml

# Add ElastiCache component
kustomize edit add component components/elasticache
kubectl apply -k .
```

## Monitoring and Observability

### AWS X-Ray

After enabling AWS cloud operations, you can view distributed traces in the AWS X-Ray console:

1. Open the [AWS X-Ray Console](https://console.aws.amazon.com/xray/)
2. Navigate to "Traces" to see request traces
3. Use "Service Map" to visualize service dependencies

### Amazon CloudWatch

Monitor your application metrics and logs:

1. **Metrics**: View custom application metrics in CloudWatch
2. **Logs**: Container logs are automatically sent to CloudWatch Logs
3. **Dashboards**: Create custom dashboards for monitoring

### Container Insights

Enable Container Insights for additional EKS monitoring:

```bash
curl https://raw.githubusercontent.com/aws-samples/amazon-cloudwatch-container-insights/latest/k8s-deployment-manifest-templates/deployment-mode/daemonset/container-insights-monitoring/quickstart/cwagent-fluentd-quickstart.yaml | sed "s/{{cluster_name}}/${CLUSTER_NAME}/;s/{{region_name}}/${AWS_REGION}/" | kubectl apply -f -
```

## Security Best Practices

### Network Security

- **Private Subnets**: EKS nodes are deployed in private subnets
- **Security Groups**: Restrictive security groups control traffic
- **NACLs**: Network ACLs provide additional subnet-level security

### IAM and RBAC

- **IRSA**: IAM Roles for Service Accounts for fine-grained permissions
- **RBAC**: Kubernetes Role-Based Access Control
- **Least Privilege**: Minimal required permissions for each service

### Pod Security

- **Security Contexts**: Non-root containers where possible
- **Network Policies**: Control pod-to-pod communication
- **Pod Security Standards**: Implement appropriate security standards

## Cost Optimization

### Right-sizing

- **Instance Types**: Choose appropriate instance types for your workload
- **Auto Scaling**: Use cluster autoscaler and horizontal pod autoscaler
- **Spot Instances**: Consider using Spot instances for non-critical workloads

### Storage

- **EBS Optimization**: Use GP3 volumes for better price/performance
- **Storage Classes**: Use appropriate storage classes for different needs

### ElastiCache

- **Reserved Instances**: Use reserved instances for predictable workloads
- **Appropriate Sizing**: Right-size your cache instances

## Troubleshooting

### Common Issues

1. **Pods stuck in Pending state**:
   - Check node capacity: `kubectl describe nodes`
   - Verify security groups allow necessary traffic

2. **Load Balancer not provisioning**:
   - Check AWS Load Balancer Controller logs
   - Verify IAM permissions for the controller

3. **Application not accessible**:
   - Check service endpoints: `kubectl get endpoints`
   - Verify security group rules

### Debugging Commands

```bash
# Check cluster status
kubectl get nodes
kubectl get pods --all-namespaces

# Check AWS Load Balancer Controller
kubectl logs -n kube-system deployment/aws-load-balancer-controller

# Check application logs
kubectl logs -l app=frontend

# Describe problematic resources
kubectl describe pod <pod-name>
kubectl describe service <service-name>
```

## Cleanup

To avoid ongoing charges, clean up the resources when you're done:

```bash
# Destroy the infrastructure
cd terraform-aws
terraform destroy
```

This will remove:
- EKS cluster and node groups
- VPC and associated networking resources
- Load balancers and security groups
- ElastiCache cluster (if created)

## Next Steps

- **Production Readiness**: Review the [production checklist](production-checklist.md)
- **CI/CD Integration**: Set up automated deployments with AWS CodePipeline or GitHub Actions
- **Multi-Environment**: Deploy to multiple environments (dev, staging, prod)
- **Disaster Recovery**: Implement backup and disaster recovery strategies

## Related Resources

- [Amazon EKS User Guide](https://docs.aws.amazon.com/eks/latest/userguide/)
- [AWS Load Balancer Controller](https://kubernetes-sigs.github.io/aws-load-balancer-controller/)
- [Amazon ElastiCache](https://docs.aws.amazon.com/elasticache/)
- [AWS X-Ray](https://docs.aws.amazon.com/xray/)
- [Amazon CloudWatch](https://docs.aws.amazon.com/cloudwatch/)
