# E-commerce app AWS EKS

**Online Boutique** is a cloud-first microservices demo application.  The application is a
web-based e-commerce app where users can browse items, add them to the cart, and purchase them.

This application demonstrates how developers can deploy and run microservices on AWS, specifically using [Amazon Elastic Kubernetes Service (EKS)](https://aws.amazon.com/eks/) for container orchestration. The setup includes comprehensive monitoring with [Prometheus](https://prometheus.io/) for metrics collection and [Grafana](https://grafana.com/) for visualization and dashboards. Optional integrations include [AWS CloudWatch](https://aws.amazon.com/cloudwatch/) for logging, [Amazon ElastiCache](https://aws.amazon.com/elasticache/) for caching, and [AWS X-Ray](https://aws.amazon.com/xray/) for distributed tracing. This application works on any Kubernetes cluster.

If you're using this demo, please **★Star** this repository to show your interest!

<!-- <p align="center">
<img src="/src/frontend/static/icons/Hipster_HeroLogoMaroon.svg" width="300" alt="Online Boutique" />
</p> -->

**Note to Googlers:** Please fill out the form at [go/microservices-demo](http://go/microservices-demo).

## Architecture

**Online Boutique** is composed of 11 microservices written in different
languages that talk to each other over gRPC.

[![Architecture of
microservices](/docs/img/architecture-diagram.png)](/docs/img/architecture-diagram.png)

Find **Protocol Buffers Descriptions** at the [`./protos` directory](/protos).

| Service                                              | Language      | Description                                                                                                                       |
| ---------------------------------------------------- | ------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| [frontend](/src/frontend)                           | Go            | Exposes an HTTP server to serve the website. Does not require signup/login and generates session IDs for all users automatically. |
| [cartservice](/src/cartservice)                     | C#            | Stores the items in the user's shopping cart in Redis and retrieves it.                                                           |
| [productcatalogservice](/src/productcatalogservice) | Go            | Provides the list of products from a JSON file and ability to search products and get individual products.                        |
| [currencyservice](/src/currencyservice)             | Node.js       | Converts one money amount to another currency. Uses real values fetched from European Central Bank. It's the highest QPS service. |
| [paymentservice](/src/paymentservice)               | Node.js       | Charges the given credit card info (mock) with the given amount and returns a transaction ID.                                     |
| [shippingservice](/src/shippingservice)             | Go            | Gives shipping cost estimates based on the shopping cart. Ships items to the given address (mock)                                 |
| [emailservice](/src/emailservice)                   | Python        | Sends users an order confirmation email (mock).                                                                                   |
| [checkoutservice](/src/checkoutservice)             | Go            | Retrieves user cart, prepares order and orchestrates the payment, shipping and the email notification.                            |
| [recommendationservice](/src/recommendationservice) | Python        | Recommends other products based on what's given in the cart.                                                                      |
| [adservice](/src/adservice)                         | Java          | Provides text ads based on given context words.                                                                                   |
| [loadgenerator](/src/loadgenerator)                 | Python/Locust | Continuously sends requests imitating realistic user shopping flows to the frontend.                                              |

## Screenshots

| Home Page                                                                                                         | Checkout Screen                                                                                                    |
| ----------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| [![Screenshot of store homepage](/docs/img/online-boutique-frontend-1.png)](/docs/img/online-boutique-frontend-1.png) | [![Screenshot of checkout screen](/docs/img/online-boutique-frontend-2.png)](/docs/img/online-boutique-frontend-2.png) |

## Monitoring with Prometheus and Grafana

This project includes comprehensive monitoring capabilities using the industry-standard Prometheus and Grafana stack:

### 🔍 **Prometheus** - Metrics Collection & Storage
- **Purpose**: Collects and stores time-series metrics from all Online Boutique microservices
- **Features**: Service discovery, alerting rules, and long-term metric storage
- **Metrics Collected**: HTTP request rates, response times, error rates, resource usage, and custom business metrics

### 📊 **Grafana** - Visualization & Dashboards
- **Purpose**: Provides rich visualizations and dashboards for monitoring data
- **Features**: Pre-built Kubernetes dashboards, custom Online Boutique dashboards, and alerting
- **Dashboards**: Service performance, infrastructure health, and business KPIs

### Quick Monitoring Setup

Deploy the complete monitoring stack with official Helm charts:

```bash
# Add Helm repositories
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

# Create monitoring namespace
kubectl create namespace monitoring

# Deploy Prometheus + Grafana stack
helm install prometheus prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --set prometheus.prometheusSpec.retention=15d \
  --set grafana.adminPassword=admin123 \
  --set grafana.service.type=LoadBalancer
```

### Access Monitoring UIs

```bash
# Access Prometheus (metrics and targets)
kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090
# Visit: http://localhost:9090

# Access Grafana (dashboards and visualization)
kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80
# Visit: http://localhost:3000 (admin/admin123)
```

### Key Monitoring Features

- **🚀 Real-time Metrics**: Monitor request rates, latency, and errors across all services
- **📈 Custom Dashboards**: Pre-configured dashboards for microservices and Kubernetes infrastructure
- **🚨 Alerting**: Automated alerts for high error rates, slow response times, and resource issues
- **📱 Multi-service Visibility**: Track dependencies and performance across the entire application stack
- **💾 Persistent Storage**: Long-term metric retention for trend analysis and capacity planning

For detailed setup instructions, troubleshooting, and advanced configuration, see the [Monitoring Guide](/docs/monitoring-guide.md).

## Quickstart (EKS)

1. Ensure you have the following requirements:
   - [AWS Account](https://aws.amazon.com/account/) with appropriate permissions.
   - Shell environment with `aws`, `eksctl`, `git`, and `kubectl` installed.
   - [AWS CLI configured](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-quickstart.html) with your credentials.

2. Clone this repository.

   ```sh
   git clone https://github.com/your-repo/ecommerce-aws-eks-helm-k8s.git
   cd ecommerce-aws-eks-helm-k8s/
   ```

3. Set the AWS region and cluster name.

   ```sh
   export AWS_REGION=us-west-2
   export CLUSTER_NAME=online-boutique
   ```

   You can substitute `us-west-2` with your preferred AWS region.

4. Create an EKS cluster.

   ```sh
   eksctl create cluster \
     --name ${CLUSTER_NAME} \
     --region ${AWS_REGION} \
     --nodegroup-name standard-workers \
     --node-type t3.medium \
     --nodes 3 \
     --nodes-min 1 \
     --nodes-max 4 \
     --managed
   ```

   Creating the cluster may take 10-15 minutes.

5. Deploy Online Boutique to the cluster using Helm.

   ```sh
   helm install online-boutique ./helm-chart
   ```

   Alternatively, you can deploy using Kubernetes manifests:

   ```sh
   kubectl apply -f ./release/kubernetes-manifests.yaml
   ```

6. Wait for the pods to be ready.

   ```sh
   kubectl get pods
   ```

   After a few minutes, you should see the Pods in a `Running` state:

   ```
   NAME                                     READY   STATUS    RESTARTS   AGE
   adservice-76bdd69666-ckc5j               1/1     Running   0          2m58s
   cartservice-66d497c6b7-dp5jr             1/1     Running   0          2m59s
   checkoutservice-666c784bd6-4jd22         1/1     Running   0          3m1s
   currencyservice-5d5d496984-4jmd7         1/1     Running   0          2m59s
   emailservice-667457d9d6-75jcq            1/1     Running   0          3m2s
   frontend-6b8d69b9fb-wjqdg                1/1     Running   0          3m1s
   loadgenerator-665b5cd444-gwqdq           1/1     Running   0          3m
   paymentservice-68596d6dd6-bf6bv          1/1     Running   0          3m
   productcatalogservice-557d474574-888kr   1/1     Running   0          3m
   recommendationservice-69c56b74d4-7z8r5   1/1     Running   0          3m1s
   redis-cart-5f59546cdd-5jnqf              1/1     Running   0          2m58s
   shippingservice-6ccc89f8fd-v686r         1/1     Running   0          2m58s
   ```

7. Access the web frontend in a browser using the frontend's external IP.

   ```sh
   kubectl get service frontend-external | awk '{print $4}'
   ```

   Visit `http://EXTERNAL_IP` in a web browser to access your instance of Online Boutique.

8. Congrats! You've deployed Online Boutique on AWS EKS. To deploy different variations of Online Boutique (e.g., with AWS X-Ray tracing, Istio, etc.), see the [Additional deployment options](#additional-deployment-options) section below.

9. Once you are done with it, delete the EKS cluster.

   ```sh
   eksctl delete cluster --name ${CLUSTER_NAME} --region ${AWS_REGION}
   ```

   Deleting the cluster may take a few minutes.

## Additional deployment options

- **🔍 Monitoring with Prometheus & Grafana**: [Complete monitoring setup guide](/docs/monitoring-guide.md) with metrics collection, visualization, and alerting for production environments.
- **🚀 Terraform (AWS)**: [See these instructions](/docs/aws-deployment-guide.md) to learn how to deploy Online Boutique on Amazon EKS using Terraform.
- **⚙️ Helm Charts**: Use the included Helm charts in the `/helm-chart` directory for easier deployment and configuration management.
- **☁️ AWS Cloud Operations**: [See these instructions](/kustomize/components/aws-cloud-operations/README.md) to integrate with AWS X-Ray and CloudWatch.
- **💾 Amazon ElastiCache**: [See these instructions](/kustomize/components/elasticache/README.md) to use ElastiCache instead of in-cluster Redis.
- **🕸️ Istio / Service Mesh**: [See these instructions](/kustomize/components/service-mesh-istio/README.md) to deploy Online Boutique alongside an Istio-backed service mesh.
- **🔧 Non-EKS clusters (Minikube, Kind, etc)**: See the [Development guide](/docs/development-guide.md) to learn how you can deploy Online Boutique on non-EKS clusters.
- **🤖 AI assistant using Amazon Bedrock**: [See these instructions](/kustomize/components/shopping-assistant/README.md) to deploy an AI assistant that suggests products to purchase based on an image.
- **🌐 Terraform (Google Cloud)**: [See these instructions](/terraform) to learn how to deploy Online Boutique on GKE using [Terraform](https://www.terraform.io/intro).
- **📦 And more**: The [`/kustomize` directory](/kustomize) contains instructions for customizing the deployment of Online Boutique with other variations.

## Documentation

- **📊 [Monitoring Guide](/docs/monitoring-guide.md)** - Complete setup guide for Prometheus and Grafana monitoring stack with dashboards, alerting, and troubleshooting.
- **🔧 [Development Guide](/docs/development-guide.md)** - Learn how to run and develop this app locally with skaffold and Docker.
- **☁️ [AWS Deployment Guide](/docs/aws-deployment-guide.md)** - Detailed AWS-specific deployment instructions and best practices.
- **⚙️ [Manual Helm Deployment](/docs/manual-helm-deployment-guide.md)** - Step-by-step Helm-based deployment procedures.
- **🛠️ [Troubleshooting Guide](/docs/troubleshooting-guide.md)** - Common issues, solutions, and debugging techniques.

