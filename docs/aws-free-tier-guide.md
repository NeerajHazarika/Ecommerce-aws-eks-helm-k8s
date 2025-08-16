# AWS Free Tier Deployment Guide

## Can this microservices demo run on AWS Free Tier?

**Short Answer**: Not entirely on free tier, but very close with optimizations!

## Resource Analysis

### AWS Free Tier Limitations:
- **EC2**: 750 hours/month of t2.micro (1 vCPU, 1GB RAM) for 12 months
- **EKS**: $0.10/hour cluster fee (not covered by free tier)
- **Storage**: 30GB EBS General Purpose (SSD)
- **Data Transfer**: 1GB/month free

### This App's Requirements:

#### Original Configuration:
- **Total CPU Requests**: 1400m (1.4 vCPU)
- **Total Memory Requests**: ~1.4GB
- **With Kubernetes overhead**: ~2GB total needed

#### Optimized Configuration (values-free-tier.yaml):
- **Total CPU Requests**: 450m (0.45 vCPU) 
- **Total Memory Requests**: ~500MB
- **With Kubernetes overhead**: ~1.2GB total needed

## Deployment Options

### Option 1: Minimal Cost Setup (Recommended)
- **Instance Type**: t3.small (2 vCPU, 2GB RAM)
- **Node Count**: 2 nodes
- **Monthly Cost**: ~$32-40/month
- **What's included**: Full microservices demo

```bash
# Use the optimized configuration
cd terraform-aws
terraform apply

# Deploy with reduced resources
helm upgrade --install online-boutique ../helm-chart \
  -f ../helm-chart/values-free-tier.yaml \
  --namespace default
```

### Option 2: Absolute Minimum (Limited Functionality)
- **Instance Type**: t3.micro (2 vCPU, 1GB RAM)  
- **Node Count**: 1 node
- **Monthly Cost**: ~$10-15/month
- **Limitations**: May have pod evictions, slower performance

```bash
# Update Terraform for t3.micro
sed -i 's/t3.small/t3.micro/g' terraform-aws/terraform.tfvars
sed -i 's/node_desired_size = 2/node_desired_size = 1/g' terraform-aws/terraform.tfvars

terraform apply

# Deploy with minimal services (disable some microservices)
helm upgrade --install online-boutique ../helm-chart \
  -f ../helm-chart/values-free-tier.yaml \
  --set recommendationService.create=false \
  --set adService.create=false \
  --namespace default
```

### Option 3: True Free Tier (Not Recommended)
- **Instance Type**: t2.micro (1 vCPU, 1GB RAM)
- **Node Count**: 1 node  
- **Monthly Cost**: $7.20 (EKS cluster fee only)
- **Status**: ❌ **Will not work reliably**

**Why it won't work:**
- Kubernetes itself needs ~400-500MB
- Our optimized app needs ~500MB
- Total: ~1GB (no headroom for bursts)
- Risk of out-of-memory kills

## Cost Breakdown (Monthly)

| Component | Free Tier | t3.micro | t3.small |
|-----------|-----------|----------|----------|
| **EKS Cluster** | $7.20 | $7.20 | $7.20 |
| **EC2 Instances** | $0 (750h free) | $9.50 | $33.60 |
| **EBS Storage** | $0 (30GB free) | $3.00 | $6.00 |
| **Load Balancer** | $16.20 | $16.20 | $16.20 |
| **Data Transfer** | $0 (1GB free) | $2.00 | $2.00 |
| **Total** | $23.40* | $37.90 | $65.00 |

*Free tier total assumes 1x t2.micro for 12 months, then regular pricing

## Recommended Approach

### For Learning/Testing (Recommended):
```bash
# 1. Use t3.small with optimized resources
cd terraform-aws
terraform apply

# 2. Deploy with free-tier optimized configuration
helm install online-boutique ../helm-chart \
  -f ../helm-chart/values-free-tier.yaml

# 3. Access the application
kubectl get svc frontend-external
```

### For Absolute Minimum Cost:
```bash
# 1. Use single t3.micro node
# Edit terraform-aws/terraform.tfvars:
echo 'node_instance_types = ["t3.micro"]' >> terraform-aws/terraform.tfvars
echo 'node_desired_size = 1' >> terraform-aws/terraform.tfvars

# 2. Deploy with minimal services
helm install online-boutique ../helm-chart \
  -f ../helm-chart/values-free-tier.yaml \
  --set loadGenerator.create=false \
  --set recommendationService.create=false
```

## Performance Expectations

### With t3.small (Recommended):
- ✅ All microservices running
- ✅ Responsive UI
- ✅ Stable performance
- ⚠️ ~$40/month cost

### With t3.micro (Budget):
- ⚠️ Some services may be slow
- ⚠️ Occasional pod restarts
- ⚠️ Limited concurrent users
- ✅ ~$15/month cost

### With t2.micro (Free Tier):
- ❌ Frequent out-of-memory errors
- ❌ Pod evictions
- ❌ Unreliable operation
- ✅ Technically "free" for compute

## Optimizations Made

The `values-free-tier.yaml` configuration includes:

1. **Reduced Resource Requests**: Cut CPU/memory requests by 70%
2. **Disabled Load Generator**: Removes the most resource-intensive pod
3. **Simplified Configuration**: Disabled monitoring and advanced features
4. **In-cluster Redis**: Avoids ElastiCache costs

## Monitoring Costs

```bash
# Check actual resource usage
kubectl top nodes
kubectl top pods

# Monitor costs in AWS Console
aws ce get-cost-and-usage \
  --time-period Start=2025-08-01,End=2025-08-14 \
  --granularity MONTHLY \
  --metrics BlendedCost
```

## Recommendation

**For learning**: Use t3.small (2GB RAM) with optimized configuration for ~$40/month
**For production**: Use t3.medium or larger for stability

The free tier t2.micro simply doesn't have enough memory to reliably run 10+ microservices, even with aggressive optimization.
