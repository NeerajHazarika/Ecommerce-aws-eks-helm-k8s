# Manual Deployment Guide: Helm Chart Only

This guide walks you through deploying the Online Boutique microservices demo on AWS EKS using only Helm charts, without Terraform automation.

## Prerequisites

### 1. Required Tools
```bash
# Install AWS CLI
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install

# Install kubectl
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl
sudo mv kubectl /usr/local/bin/

# Install eksctl
curl --silent --location "https://github.com/weaveworks/eksctl/releases/latest/download/eksctl_$(uname -s)_amd64.tar.gz" | tar xz -C /tmp
sudo mv /tmp/eksctl /usr/local/bin

# Install Helm
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

### 2. AWS Configuration
```bash
# Configure AWS credentials
aws configure
# Enter your Access Key ID, Secret Access Key, Region (e.g., us-west-2), and output format (json)

# Verify configuration
aws sts get-caller-identity
```

## Step 1: Create EKS Cluster

### Option A: Using eksctl (Recommended)
```bash
# Create cluster with optimized settings for cost
eksctl create cluster \
  --name online-boutique \
  --region eu-central-1 \
  --nodegroup-name standard-workers \
  --node-type t3.small \
  --nodes 2 \
  --nodes-min 1 \
  --nodes-max 3 \
  --managed \
  --with-oidc \
  --ssh-access \
  --ssh-public-key your-key-name

# This takes 15-20 minutes
```

### Option B: Using AWS CLI (More control)
```bash
# 1. Create the cluster
aws eks create-cluster \
  --name online-boutique \
  --version 1.28 \
  --role-arn arn:aws:iam::YOUR_ACCOUNT_ID:role/eksServiceRole \
  --resources-vpc-config subnetIds=subnet-12345,subnet-67890

# 2. Wait for cluster to be active
aws eks wait cluster-active --name online-boutique

# 3. Create node group
aws eks create-nodegroup \
  --cluster-name online-boutique \
  --nodegroup-name standard-workers \
  --instance-types t3.small \
  --scaling-config minSize=1,maxSize=3,desiredSize=2 \
  --node-role arn:aws:iam::YOUR_ACCOUNT_ID:role/NodeInstanceRole \
  --subnets subnet-12345 subnet-67890
```

## Step 2: Configure kubectl

```bash
# Update kubeconfig to connect to your cluster
aws eks update-kubeconfig --region eu-central-1 --name online-boutique

# Verify connection
kubectl get nodes
kubectl get svc
```

## Step 3: Install AWS Load Balancer Controller

### 3.1 Create IAM Role and Policy
```bash
# Download IAM policy
curl -O https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v2.6.0/docs/install/iam_policy.json

# Create IAM policy
aws iam create-policy \
    --policy-name AWSLoadBalancerControllerIAMPolicy \
    --policy-document file://iam_policy.json

# Create IAM role and service account
eksctl create iamserviceaccount \
  --cluster=online-boutique \
  --namespace=kube-system \
  --name=aws-load-balancer-controller \
  --role-name AmazonEKSLoadBalancerControllerRole \
  --attach-policy-arn=arn:aws:iam::YOUR_ACCOUNT_ID:policy/AWSLoadBalancerControllerIAMPolicy \
  --approve \
  --region=eu-central-1
```

### 3.2 Install the Controller
```bash
# Add EKS Helm repository
helm repo add eks https://aws.github.io/eks-charts
helm repo update

# Install AWS Load Balancer Controller
helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --set clusterName=online-boutique \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller

# Verify installation
kubectl get deployment -n kube-system aws-load-balancer-controller
```

## Step 4: Build and Push Container Images to Docker Hub

### Option A: Use Pre-built Images (Easiest)
The Helm chart is already configured to use public images, so you can skip this step.

### Option B: Build and Push to Your Docker Hub (Recommended for Customization)

#### 4.1 Create Docker Hub Account and Login
```bash
# Create account at https://hub.docker.com/ if you don't have one

# Login to Docker Hub
docker login
# Enter your Docker Hub username and password
```

#### 4.2 Build and Push All Service Images
```bash
# Set your Docker Hub username
export DOCKER_USERNAME=your-dockerhub-username

# Build and push all microservices
# Note: cartservice has Dockerfile in src/cartservice/src/

# 1. Ad Service
docker build -t $DOCKER_USERNAME/microservices-demo:adservice ./src/adservice
docker push $DOCKER_USERNAME/microservices-demo:adservice

# 2. Cart Service (Dockerfile is in src subdirectory)
docker build -t $DOCKER_USERNAME/microservices-demo:cartservice ./src/cartservice/src
docker push $DOCKER_USERNAME/microservices-demo:cartservice

# 3. Checkout Service
docker build -t $DOCKER_USERNAME/microservices-demo:checkoutservice ./src/checkoutservice
docker push $DOCKER_USERNAME/microservices-demo:checkoutservice

# 4. Currency Service
docker build -t $DOCKER_USERNAME/microservices-demo:currencyservice ./src/currencyservice
docker push $DOCKER_USERNAME/microservices-demo:currencyservice

# 5. Email Service
docker build -t $DOCKER_USERNAME/microservices-demo:emailservice ./src/emailservice
docker push $DOCKER_USERNAME/microservices-demo:emailservice

# 6. Frontend
docker build -t $DOCKER_USERNAME/microservices-demo:frontend ./src/frontend
docker push $DOCKER_USERNAME/microservices-demo:frontend

# 7. Load Generator
docker build -t $DOCKER_USERNAME/microservices-demo:loadgenerator ./src/loadgenerator
docker push $DOCKER_USERNAME/microservices-demo:loadgenerator

# 8. Payment Service
docker build -t $DOCKER_USERNAME/microservices-demo:paymentservice ./src/paymentservice
docker push $DOCKER_USERNAME/microservices-demo:paymentservice

# 9. Product Catalog Service
docker build -t $DOCKER_USERNAME/microservices-demo:productcatalogservice ./src/productcatalogservice
docker push $DOCKER_USERNAME/microservices-demo:productcatalogservice

# 10. Recommendation Service
docker build -t $DOCKER_USERNAME/microservices-demo:recommendationservice ./src/recommendationservice
docker push $DOCKER_USERNAME/microservices-demo:recommendationservice

# 11. Shipping Service
docker build -t $DOCKER_USERNAME/microservices-demo:shippingservice ./src/shippingservice
docker push $DOCKER_USERNAME/microservices-demo:shippingservice

# 12. Shopping Assistant Service (Optional)
docker build -t $DOCKER_USERNAME/microservices-demo:shoppingassistantservice ./src/shoppingassistantservice
docker push $DOCKER_USERNAME/microservices-demo:shoppingassistantservice
```

#### 4.3 Alternative: Build All at Once Script
```bash
#!/bin/bash
set -e

export DOCKER_USERNAME=your-dockerhub-username

# Array of services and their build contexts
declare -A services=(
    ["adservice"]="./src/adservice"
    ["cartservice"]="./src/cartservice/src"  # Note: different path
    ["checkoutservice"]="./src/checkoutservice"
    ["currencyservice"]="./src/currencyservice"
    ["emailservice"]="./src/emailservice"
    ["frontend"]="./src/frontend"
    ["loadgenerator"]="./src/loadgenerator"
    ["paymentservice"]="./src/paymentservice"
    ["productcatalogservice"]="./src/productcatalogservice"
    ["recommendationservice"]="./src/recommendationservice"
    ["shippingservice"]="./src/shippingservice"
    ["shoppingassistantservice"]="./src/shoppingassistantservice"
)

echo "Building and pushing images to Docker Hub..."

for service in "${!services[@]}"; do
    echo "Building $service..."
    docker build -t $DOCKER_USERNAME/microservices-demo:$service ${services[$service]}
    
    echo "Pushing $service..."
    docker push $DOCKER_USERNAME/microservices-demo:$service
    
    echo "✅ Completed $service"
done

echo "🎉 All images built and pushed successfully!"
```

#### 4.4 Verify Images on Docker Hub
```bash
# List your repositories
curl -s "https://hub.docker.com/v2/repositories/$DOCKER_USERNAME/" | jq '.results[].name'

# Or check on the web at: https://hub.docker.com/repositories/$DOCKER_USERNAME
```

## Step 5: Deploy the Application

### 5.1 Basic Deployment (Recommended for small clusters)
```bash
# Navigate to the helm chart directory
cd helm-chart

# Deploy with free-tier optimized resources
helm install online-boutique . \
  -f values-free-tier.yaml \
  --namespace default \
  --create-namespace
```

### 5.2 Full Deployment (For larger clusters)
```bash
# Deploy with default resources
helm install online-boutique . \
  --set frontend.platform=aws \
  --set images.repository=gcr.io/google-samples/microservices-demo \
  --namespace default \
  --create-namespace
```

### 5.3 Custom Deployment (With your own Docker Hub images)
```bash
# Deploy with custom Docker Hub images
export DOCKER_USERNAME=your-dockerhub-username

helm install online-boutique . \
  -f values-free-tier.yaml \
  --set images.repository=$DOCKER_USERNAME/microservices-demo \
  --set frontend.platform=aws \
  --namespace default \
  --create-namespace
```

## Step 6: Verify Deployment

```bash
# Check pod status
kubectl get pods

# Wait for all pods to be ready
kubectl wait --for=condition=ready pod --all --timeout=300s

# Check services
kubectl get svc

# Check ingress/load balancer
kubectl get ingress
```

## Step 7: Access the Application

### 7.1 Get the Frontend URL
```bash
# Get the external IP/URL
kubectl get service frontend-external

# If using LoadBalancer type
FRONTEND_URL=$(kubectl get service frontend-external -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
echo "Application URL: http://$FRONTEND_URL"
```

### 7.2 Alternative: Port Forward (for testing)
```bash
# Port forward if no external access
kubectl port-forward svc/frontend 8080:80

# Access at http://localhost:8080
```

## Step 8: Enable Monitoring (Optional)

### 8.1 Add AWS X-Ray Support
```bash
# Create service account for X-Ray
eksctl create iamserviceaccount \
  --name otel-collector \
  --namespace default \
  --cluster online-boutique \
  --attach-policy-arn arn:aws:iam::aws:policy/AWSXRayDaemonWriteAccess \
  --attach-policy-arn arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy \
  --approve

# Upgrade deployment with monitoring
helm upgrade online-boutique . \
  -f values-free-tier.yaml \
  --set awsCloudOperations.xray=true \
  --set awsCloudOperations.cloudwatch=true \
  --namespace default
```

## Step 9: Scale and Optimize

### 9.1 Scale Services
```bash
# Scale individual services
kubectl scale deployment frontend --replicas=2
kubectl scale deployment productcatalogservice --replicas=2

# Or upgrade Helm release
helm upgrade online-boutique . \
  -f values-free-tier.yaml \
  --set frontend.replicas=2 \
  --namespace default
```

### 9.2 Enable Autoscaling
```bash
# Install metrics server if not present
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# Create HPA for frontend
kubectl autoscale deployment frontend --cpu-percent=50 --min=1 --max=5
```

## Troubleshooting

### Common Issues

1. **Pods stuck in Pending state**
   ```bash
   # Check node resources
   kubectl top nodes
   kubectl describe node
   
   # Check pod events
   kubectl describe pod POD_NAME
   ```

2. **Out of Memory errors**
   ```bash
   # Reduce resource requests
   helm upgrade online-boutique . \
     --set cartService.resources.requests.memory=32Mi \
     --set adService.resources.requests.memory=32Mi
   ```

3. **LoadBalancer not getting external IP**
   ```bash
   # Check AWS Load Balancer Controller logs
   kubectl logs -n kube-system deployment/aws-load-balancer-controller
   
   # Verify security groups and subnets are tagged properly
   aws ec2 describe-subnets --filters "Name=vpc-id,Values=YOUR_VPC_ID"
   ```

4. **Image pull errors**
   ```bash
   # Check if using correct image repository
   kubectl describe pod POD_NAME
   
   # Update image repository
   helm upgrade online-boutique . \
     --set images.repository=gcr.io/google-samples/microservices-demo
   ```

## Cost Optimization Tips

1. **Use Spot Instances**
   ```bash
   # Create spot node group
   eksctl create nodegroup \
     --cluster online-boutique \
     --spot \
     --instance-types t3.small,t3.medium \
     --nodes-min 1 \
     --nodes-max 3
   ```

2. **Schedule Cluster Downtime**
   ```bash
   # Scale down to 0 during off-hours
   kubectl scale deployment --all --replicas=0
   
   # Scale back up
   helm upgrade online-boutique . -f values-free-tier.yaml
   ```

3. **Use Resource Limits**
   ```bash
   # The free-tier values already include optimized limits
   helm upgrade online-boutique . -f values-free-tier.yaml
   ```

## Cleanup

```bash
# Delete the application
helm uninstall online-boutique

# Delete the cluster (this will delete all resources)
eksctl delete cluster --name online-boutique

# Or manually delete resources
aws eks delete-nodegroup --cluster-name online-boutique --nodegroup-name standard-workers
aws eks delete-cluster --name online-boutique
```

## Next Steps

1. **Set up CI/CD**: Use GitHub Actions or AWS CodePipeline
2. **Add Monitoring**: Integrate with Prometheus/Grafana
3. **Security**: Implement network policies and pod security standards
4. **Backup**: Set up Velero for cluster backups
5. **Production**: Move to production-ready configurations

## Estimated Costs

- **EKS Cluster**: $72/month
- **2x t3.small nodes**: $67/month  
- **Load Balancer**: $16/month
- **Total**: ~$155/month

For development, you can use 1x t3.micro node (~$10/month) with the free-tier configuration.
