#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
k(){ kubectl --context minikube -n kube-system "$@"; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
ip=$(minikube -p minikube ip)
docker exec minikube openssl x509 -in /var/lib/kubelet/pki/kubelet.crt >"$tmp/kubelet.crt"
openssl x509 -in "$tmp/kubelet.crt" -checkhost minikube -noout | grep -q 'does match'
openssl req -x509 -newkey rsa:3072 -nodes -days 365 -subj /CN=metrics-server.kube-system.svc \
  -addext subjectAltName=DNS:metrics-server.kube-system.svc,DNS:metrics-server.kube-system.svc.cluster.local \
  -keyout "$tmp/tls.key" -out "$tmp/tls.crt" 2>/dev/null
# Only the serving certificate and the public kubelet certificate are trusted.
k create secret generic watchdesk-metrics-tls --from-file="$tmp" --dry-run=client -o yaml | k apply --server-side -f -
k apply -f metrics-access.yaml
sed "s/NODE_IP/$ip/" metrics.yaml | k apply -f -
sed "s/CA_BUNDLE/$(base64 -w0 "$tmp/tls.crt")/" metrics-api.yaml.in | k apply -f -
k rollout restart deploy/metrics-server
k rollout status deploy/metrics-server --timeout=180s
for i in {1..24}; do k top nodes 2>/dev/null && exit 0; sleep 5; done
exit 1
