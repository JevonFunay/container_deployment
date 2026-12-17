#!/bin/bash
set -euxo pipefail

# Catat semua progres ke /var/log/user-data.log agar mudah dipantau
exec > >(tee /var/log/user-data.log | logger -t user-data -s 2>/dev/console) 2>&1

# 1. Buat Swap 2 GB sebagai cadangan memori
if [ ! -f /swapfile ]; then
  dd if=/dev/zero of=/swapfile bs=128M count=16
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile swap swap defaults 0 0' >> /etc/fstab
fi

# 2. Install Docker & Git
dnf update -y
dnf install -y docker git tar gzip
systemctl enable --now docker
usermod -aG docker ec2-user

# 3. Install kubectl, Minikube, dan Helm
KUBECTL_VER=$(curl -L -s https://dl.k8s.io/release/stable.txt)
curl -LO "https://dl.k8s.io/release/$KUBECTL_VER/bin/linux/amd64/kubectl"
install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
rm -f kubectl

curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
install -o root -g root -m 0755 minikube-linux-amd64 /usr/local/bin/minikube
rm -f minikube-linux-amd64

curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

# 4. Jalankan Minikube, lalu install ingress-nginx & cert-manager sebagai ec2-user
sudo -u ec2-user -i bash -s <<'K8S_EOF'
set -euxo pipefail
export PATH="/usr/local/bin:$PATH"

minikube start --driver=docker --cpus=2 --memory=2800mb

helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo add jetstack https://charts.jetstack.io
helm repo update

helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx --create-namespace \
  --set controller.publishService.enabled=true --set controller.service.type=NodePort \
  --wait --timeout 5m

helm upgrade --install cert-manager jetstack/cert-manager \
  --namespace cert-manager --create-namespace \
  --set crds.enabled=true \
  --wait --timeout 5m
K8S_EOF

# 5. Aktifkan port-forwarding permanen port 80 & 443 ke Ingress Controller
cat > /etc/systemd/system/k8s-ingress-forward.service <<'SVC_EOF'
[Unit]
Description=Port-forward EC2 80/443 ke Minikube Ingress
After=network.target docker.service

[Service]
Type=simple
ExecStart=/usr/local/bin/kubectl port-forward --kubeconfig /home/ec2-user/.kube/config -n ingress-nginx service/ingress-nginx-controller 80:80 443:443 --address 0.0.0.0
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
SVC_EOF

systemctl daemon-reload
systemctl enable --now k8s-ingress-forward.service
sleep 5

# 6. Clone repo GitHub, buat Secret MySQL, lalu deploy seluruh manifest k8s/
sudo -u ec2-user -i bash -s <<'DEPLOY_EOF'
set -euxo pipefail
export PATH="/usr/local/bin:$PATH"

git clone '${repo_url}' /home/ec2-user/container_deployment
cd /home/ec2-user/container_deployment

kubectl apply -f k8s/namespace.yaml

kubectl create secret generic mysql-secret \
  -n inventaris \
  --from-literal=DB_NAME='${db_name}' \
  --from-literal=DB_USER='${db_user}' \
  --from-literal=DB_PASSWORD='${db_password}' \
  --from-literal=MYSQL_ROOT_PASSWORD='${mysql_root_password}' \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl apply \
  -f k8s/mysql-pvc.yaml \
  -f k8s/mysql-configmap.yaml \
  -f k8s/mysql-service.yaml \
  -f k8s/mysql-deployment.yaml \
  -f k8s/app-service.yaml \
  -f k8s/app-deployment.yaml \
  -f k8s/issuer.yaml \
  -f k8s/certificate.yaml \
  -f k8s/ingress.yaml

kubectl rollout status deployment/mysql -n inventaris --timeout=180s
kubectl rollout status deployment/inventaris-app -n inventaris --timeout=180s
DEPLOY_EOF

echo "=== DEPLOYMENT OTOMATIS KUBERNETES + HTTPS SELESAI ==="
