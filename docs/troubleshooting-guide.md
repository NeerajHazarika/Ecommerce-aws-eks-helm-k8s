# Quick Troubleshooting Guide

## Common Issues and Solutions

### 1. Pod Stuck in Pending State

**Symptoms:**
```bash
$ kubectl get pods
NAME                                     READY   STATUS    RESTARTS   AGE
adservice-76bdd69666-ckc5j               0/1     Pending   0          2m
```

**Solutions:**
```bash
# Check node resources
kubectl top nodes
kubectl describe node

# Check pod details
kubectl describe pod POD_NAME

# Common fixes:
# - Scale down load generator (resource hungry)
helm upgrade online-boutique ./helm-chart \
  --set loadGenerator.create=false

# - Use smaller resource requests
helm upgrade online-boutique ./helm-chart \
  -f values-free-tier.yaml
```

### 2. Out of Memory (OOMKilled)

**Symptoms:**
```bash
$ kubectl get pods
NAME                                     READY   STATUS      RESTARTS   AGE
cartservice-66d497c6b7-dp5jr             0/1     OOMKilled   3          5m
```

**Solutions:**
```bash
# Reduce memory requests/limits
helm upgrade online-boutique ./helm-chart \
  --set cartService.resources.requests.memory=32Mi \
  --set cartService.resources.limits.memory=64Mi

# Or use the optimized values
helm upgrade online-boutique ./helm-chart \
  -f values-free-tier.yaml
```

### 3. LoadBalancer Service No External IP

**Symptoms:**
```bash
$ kubectl get svc frontend-external
NAME                TYPE           CLUSTER-IP     EXTERNAL-IP   PORT(S)        AGE
frontend-external   LoadBalancer   10.100.12.34   <pending>     80:30007/TCP   10m
```

**Solutions:**
```bash
# Check AWS Load Balancer Controller
kubectl get deployment -n kube-system aws-load-balancer-controller
kubectl logs -n kube-system deployment/aws-load-balancer-controller

# Ensure subnets are tagged for ELB
aws ec2 describe-subnets --filters "Name=vpc-id,Values=YOUR_VPC_ID"

# Re-install load balancer controller
helm uninstall aws-load-balancer-controller -n kube-system
# Then follow installation steps in main guide
```

### 4. Image Pull Errors

**Symptoms:**
```bash
$ kubectl describe pod POD_NAME
Events:
  Warning  Failed     2m   kubelet  Failed to pull image "your-username/microservices-demo:adservice"
```

**Solutions:**
```bash
# Check if your Docker Hub images exist
curl -s "https://hub.docker.com/v2/repositories/YOUR_USERNAME/microservices-demo/tags/" | jq '.results[].name'

# Use public images instead
helm upgrade online-boutique ./helm-chart \
  --set images.repository=gcr.io/google-samples/microservices-demo

# Or rebuild and push your images
./build-and-push-images.sh your-dockerhub-username

# Verify image names in deployment
kubectl get deployment frontend -o yaml | grep image:
```

### 5. Cluster Creation Fails

**Common Issues:**
```bash
# Insufficient permissions
aws iam list-attached-user-policies --user-name YOUR_USERNAME

# Service limits exceeded
aws service-quotas get-service-quota --service-code ec2 --quota-code L-1216C47A

# Wrong region/AZ
aws ec2 describe-availability-zones --region us-west-2
```

### 6. High Costs

**Quick Cost Reduction:**
```bash
# Use spot instances
eksctl create nodegroup \
  --cluster online-boutique \
  --spot \
  --instance-types t3.small,t3.medium

# Scale down during off-hours
kubectl scale deployment --all --replicas=0

# Use minimal configuration
helm upgrade online-boutique ./helm-chart \
  -f values-free-tier.yaml \
  --set loadGenerator.create=false \
  --set recommendationService.create=false
```

## Useful Commands

### Debugging
```bash
# Check cluster status
kubectl cluster-info
kubectl get nodes -o wide

# Check all resources
kubectl get all
kubectl get events --sort-by=.metadata.creationTimestamp

# Pod logs
kubectl logs -f deployment/frontend
kubectl logs --previous POD_NAME

# Resource usage
kubectl top nodes
kubectl top pods

# Describe resources
kubectl describe node NODE_NAME
kubectl describe pod POD_NAME
kubectl describe svc SERVICE_NAME
```

### Monitoring
```bash
# Watch pod status
watch kubectl get pods

# Monitor events
kubectl get events --watch

# Check Helm releases
helm list
helm status online-boutique
helm history online-boutique
```

### Recovery
```bash
# Restart deployment
kubectl rollout restart deployment/frontend

# Rollback Helm release
helm rollback online-boutique 1

# Force pod deletion
kubectl delete pod POD_NAME --force --grace-period=0

# Scale deployment
kubectl scale deployment frontend --replicas=2
```

## Cost Monitoring

```bash
# Check AWS costs
aws ce get-cost-and-usage \
  --time-period Start=2025-08-01,End=2025-08-14 \
  --granularity MONTHLY \
  --metrics BlendedCost

# Tag resources for cost tracking
aws ec2 create-tags \
  --resources i-1234567890abcdef0 \
  --tags Key=Project,Value=microservices-demo
```

## Complete Cleanup

```bash
# Delete application
helm uninstall online-boutique

# Delete cluster (this removes all AWS resources)
eksctl delete cluster --name online-boutique

# Verify cleanup
aws eks list-clusters
aws ec2 describe-instances --filters "Name=tag:eksctl.cluster.k8s.io/v1alpha1/cluster-name,Values=online-boutique"
```

## Emergency Stop (Minimize Costs Immediately)

```bash
# Scale all deployments to 0
kubectl scale deployment --all --replicas=0

# Or delete the entire application
helm uninstall online-boutique

# Keep cluster but stop nodes
eksctl scale nodegroup --cluster=online-boutique --name=standard-workers --nodes=0

# Full stop: delete everything
eksctl delete cluster --name online-boutique --wait
```
