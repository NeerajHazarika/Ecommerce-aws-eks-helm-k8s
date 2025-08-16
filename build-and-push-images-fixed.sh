#!/bin/bash

# Build and Push All Microservices to Docker Hub
# Usage: ./build-and-push-images.sh your-dockerhub-username

set -e

# Check if Docker Hub username is provided
if [ -z "$1" ]; then
    echo "❌ Error: Docker Hub username is required"
    echo "Usage: $0 <your-dockerhub-username>"
    echo "Example: $0 johndoe"
    echo ""
    echo "📋 Before running this script:"
    echo "   1. Create account at https://hub.docker.com"
    echo "   2. Login with: docker login"
    echo "   3. Create repository 'microservices-demo' (optional, can be auto-created)"
    exit 1
fi

DOCKER_USERNAME=$1
REPO_NAME="microservices-demo"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

# Check if Docker is running
if ! docker info >/dev/null 2>&1; then
    log_error "Docker is not running. Please start Docker first."
    exit 1
fi

# Check if logged in to Docker Hub
if ! docker info | grep -q "Username"; then
    log_warn "Not logged in to Docker Hub. Please run 'docker login' first."
    read -p "Do you want to login now? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        docker login
    else
        log_error "Please login to Docker Hub first: docker login"
        exit 1
    fi
fi

log_info "Starting build and push process for user: $DOCKER_USERNAME"
log_info "Repository: $DOCKER_USERNAME/$REPO_NAME"

# Services that can be built normally
services="adservice checkoutservice currencyservice emailservice frontend loadgenerator paymentservice productcatalogservice recommendationservice shippingservice shoppingassistantservice"

# Services requiring special buildx handling (different path or multi-platform)
problematic_services="cartservice"

total_services=12
current_service=0

log_info "Found 11 services to build and 1 service requiring buildx multi-platform"
log_warn "Note: cartservice will be built with buildx for ARM64/AMD64 compatibility"
echo ""

# Build and push each service
for service in $services; do
    current_service=$((current_service + 1))
    build_context="./src/$service"
    image_name="$DOCKER_USERNAME/$REPO_NAME:$service"
    
    log_step "[$current_service/$total_services] Processing $service"
    
    # Check if Dockerfile exists
    if [ ! -f "$build_context/Dockerfile" ]; then
        log_error "Dockerfile not found at $build_context/Dockerfile"
        continue
    fi
    
    echo "  🔨 Building $service..."
    if docker buildx build --platform linux/amd64 --push -t "$image_name" "$build_context"; then
        echo "  ✅ Build successful"
    else
        log_error "Build failed for $service"
        continue
    fi
    
    echo "  🎉 Completed $service"
    echo ""
done

# Handle cartservice separately with buildx (special path and multi-platform)
for service in $problematic_services; do
    current_service=$((current_service + 1))
    
    # Special build context for cartservice
    if [ "$service" = "cartservice" ]; then
        build_context="./src/cartservice/src"
    else
        build_context="./src/$service"
    fi
    
    image_name="$DOCKER_USERNAME/$REPO_NAME:$service"
    
    log_step "[$current_service/$total_services] Processing $service (building with buildx)"
    
    # Check if Dockerfile exists
    if [ ! -f "$build_context/Dockerfile" ]; then
        log_error "Dockerfile not found at $build_context/Dockerfile"
        continue
    fi
    
    echo "  🔨 Building $service with buildx (multi-platform)..."
    if [ "$service" = "cartservice" ]; then
        # Use the working Dockerfile.buildx for cartservice
        if docker buildx build --platform linux/amd64 -f Dockerfile.buildx --push -t "$image_name" "$build_context"; then
            echo "  ✅ Build and push successful"
        else
            log_error "Build failed for $service"
            continue
        fi
    else
        if docker buildx build --platform linux/amd64 --push -t "$image_name" "$build_context"; then
            echo "  ✅ Build and push successful"
        else
            log_error "Build failed for $service"
            continue
        fi
    fi
    
    echo "  🎉 Completed $service (buildx multi-platform)"
    echo ""
done

log_info "Build and push process completed!"
echo ""
log_info "Your images are now available at:"
echo "  https://hub.docker.com/r/$DOCKER_USERNAME/$REPO_NAME"
echo ""
log_info "To deploy with your custom images, use:"
echo "  helm install online-boutique ./helm-chart \\"
echo "    -f ./helm-chart/values-free-tier.yaml \\"
echo "    --set images.repository=$DOCKER_USERNAME/$REPO_NAME \\"
echo "    --set frontend.platform=aws"
echo ""
log_info "Or update values-free-tier.yaml with:"
echo "  images:"
echo "    repository: $DOCKER_USERNAME/$REPO_NAME"
echo "    tag: \"latest\""

# Optional: Clean up local images to save space
echo ""
read -p "Do you want to clean up local images to save disk space? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    log_info "Cleaning up local images..."
    docker system prune -f
    echo "  ✅ Cleanup completed"
fi

echo ""
log_info "🎉 All done! You can now deploy your microservices on AWS EKS!"
