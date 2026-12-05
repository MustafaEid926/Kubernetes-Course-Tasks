#!/bin/bash
# Creates the cluster user dev-user (client certificate signed by the cluster CA) and a kubeconfig context.
# Run in Git Bash (has openssl) or WSL, with kubectl pointing at the admin minikube context.
set -e
openssl genrsa -out dev-user.key 2048
openssl req -new -key dev-user.key -out dev-user.csr -subj "/CN=dev-user"
cat <<YAML | kubectl apply -f -
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: dev-user
spec:
  request: $(base64 -w0 dev-user.csr)
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 86400
  usages: [client auth]
YAML
kubectl certificate approve dev-user
sleep 2
kubectl get csr dev-user -o jsonpath='{.status.certificate}' | base64 -d > dev-user.crt
kubectl config set-credentials dev-user --client-certificate=dev-user.crt --client-key=dev-user.key --embed-certs=true
kubectl config set-context dev-user --cluster=minikube --user=dev-user --namespace=webapp-stack
echo "dev-user context created"
