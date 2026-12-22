# Daily Kubernetes & Container CLI Tools (kind, stern, trivy, dive, helmfile)
# Installed rootlessly into ~/.local/bin via 1_linux/fedora/tools.lock

# --- kind (Kubernetes in Docker / Podman) ---
kind create cluster --name lab
kind get clusters
kubectl cluster-info --context kind-lab

# Multi-node local cluster with host port mappings (Ingress 8080/8443):
cat <<'EOF' | kind create cluster --name lab-ha --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
  - role: control-plane
    extraPortMappings:
      - containerPort: 80
        hostPort: 8080
      - containerPort: 443
        hostPort: 8443
  - role: worker
  - role: worker
EOF

# Load locally built image directly into kind nodes without pushing to registry:
docker build -t myapp:dev .
kind load docker-image myapp:dev --name lab-ha
kind delete cluster --name lab-ha

# --- stern (multi-pod colorized log tailing by regex/label) ---
stern -n payments 'checkout-.*' --since 15m
stern -n default -l app=api --container nginx --exclude 'healthz'
stern -A '.*' --only-log-lines -o json | jq .

# --- trivy (image, filesystem, IaC, and live K8s security scanner) ---
trivy image --severity HIGH,CRITICAL python:3.13-slim
trivy fs --scanners vuln,secret,misconfig .
trivy config ./manifests/               # scan Kubernetes / Terraform / Dockerfile
trivy image --format cyclonedx -o sbom.json myapp:dev

# --- dive (inspect container image layer bloat & wasted space) ---
dive myapp:dev
CI=true dive myapp:dev                  # non-interactive CI efficiency gate

# --- helmfile (declarative multi-chart Helm releases + helm-diff) ---
helmfile lint
helmfile -e staging diff
helmfile -e staging sync
helmfile -e staging apply               # diff first, sync only changed charts
