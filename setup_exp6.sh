#!/usr/bin/env bash
set -Eeuo pipefail

# Purpose: create my Experiment 6 topology for fresh measurements.
# Run with sudo bash setup_exp6.sh on the Docker host.
# The original subnet is allocated, so I use 10.66.7.0/24.
# Existing containers and networks are preserved.

NET="exp6net-pajarla"
SUBNET="10.66.7.0/24"

# Stop if Docker is inaccessible or my resource names already exist.
# On failure, inspect the error; do not delete unrelated resources.
docker info >/dev/null

if docker network inspect "$NET" >/dev/null 2>&1; then
    echo "Network $NET already exists. Inspect it before rerunning."
    exit 1
fi

for name in pajarla-a pajarla-b pajarla-c pajarla-web; do
    if docker container inspect "$name" >/dev/null 2>&1; then
        echo "Container $name already exists. Inspect it before rerunning."
        exit 1
    fi
done

# Use the official images specified in the assignment.
docker pull alpine:3.20
docker pull nginx:1.27-alpine

# Create the user-defined bridge. Docker checks subnet overlap.
docker network create \
    --driver bridge \
    --subnet "$SUBNET" \
    --gateway 10.66.7.1 \
    "$NET"

# a and b share the custom bridge and have short DNS aliases.
docker run -d --name pajarla-a \
    --network "$NET" --network-alias a \
    alpine:3.20 sleep infinity

docker run -d --name pajarla-b \
    --network "$NET" --network-alias b \
    alpine:3.20 sleep infinity

# c uses Docker's default bridge for the comparison.
docker run -d --name pajarla-c \
    --network bridge \
    alpine:3.20 sleep infinity

# Publish the web container's port 80 on host port 8080.
docker run -d --name pajarla-web \
    --network "$NET" --network-alias web \
    -p 8080:80 nginx:1.27-alpine

# Install inspection tools inside the three test containers.
for name in pajarla-a pajarla-b pajarla-c; do
    docker exec "$name" apk add --no-cache iproute2 bind-tools curl
done

# Initial checks: running containers and assigned network addresses.
# Connectivity, packet capture and NAT verification follow separately.
docker ps --filter "name=pajarla-"
docker network inspect "$NET"

# Limit: this script stops on errors and leaves partial resources
# available for diagnosis. Cleanup is performed after saving evidence.
echo "Setup completed. Ready for interface and connectivity tests."
