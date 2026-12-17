#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export HELM_KUBECONTEXT=minikube
export PATH="$HOME/.local/bin:$PATH"
clusterctl(){ kubectl --context minikube "$@"; }
deskctl(){ clusterctl -n watchdesk "$@"; }
cluster(){
  docker info >/dev/null
  minikube -p minikube status >/dev/null || minikube -p minikube start --driver=docker --cpus=6 --memory=10240 --container-runtime=containerd
  docker update --cpus 6 minikube >/dev/null
  clusterctl wait --for=condition=Ready node/minikube --timeout=150s
  clusterctl create namespace watchdesk --dry-run=client -o yaml | clusterctl apply -f -
  clusterctl get storageclass
  df -h /
}
metrics(){ bash ops/metrics.sh; }
verify(){
  helm lint chart
  helm template desk chart | diff -u manifests.yaml -
  bash tests/rollback.sh
  bash tests/local.sh
}
monitor(){
  local image
  for image in $(awk '$1=="image:" {print $2}' ops/monitor.yaml); do
    docker image inspect "$image" >/dev/null 2>&1 || docker pull "$image"
    minikube -p minikube image load "$image"
  done
  deskctl apply -f ops/monitor.yaml
  deskctl rollout status deployment/observe --timeout=4m
}
ingress(){
  if clusterctl get ingressclass nginx >/dev/null 2>&1 && ! helm status edge -n watchdesk >/dev/null 2>&1; then
    echo 'Using the existing nginx class. Check its controller with kubectl get ingressclass nginx -o yaml.'
    return
  fi
  helm upgrade --install edge oci://ghcr.io/nginx/charts/nginx-ingress --version 2.9.2 -n watchdesk     --set controller.image.digest=sha256:348734d73e0e9ef7437ccd704b6227dc458faa20145ac29ea90bd1ca9d17fc7b --set controller.service.type=ClusterIP --set controller.resources.requests.cpu=50m     --set controller.resources.requests.memory=64Mi --atomic --timeout 5m
}
status(){
  deskctl get deployments,pods,pvc,svc,ingress,hpa
  helm list -n watchdesk
  clusterctl top nodes || true
  deskctl top pods || true
  docker stats --no-stream minikube
  df -h /
}
load_test(){
  local mode="$1"
  kubectl --context minikube -n watchdesk port-forward --address 127.0.0.1 svc/desk :80 >forward.log 2>&1 &
  forward_pid=$!
  trap 'kill "$forward_pid" 2>/dev/null || true' EXIT
  for attempt in {1..30}; do
    if ! kill -0 "$forward_pid" 2>/dev/null; then cat forward.log; exit 1; fi
    DESK_PORT=$(sed -nE 's/^Forwarding from 127[.]0[.]0[.]1:([0-9]+) .*/\1/p' forward.log)
    export DESK_PORT
    if [[ "$DESK_PORT" =~ ^[0-9]+$ ]] && curl -fsS "http://127.0.0.1:$DESK_PORT/ready"; then
      if [[ "$mode" == hpa ]]; then
        WATCH_HPA=1 k6 run -q -e DESK_PORT="$DESK_PORT" --summary-export=hpa-summary.json tests/load.js
        deskctl describe hpa desk
      else
        k6 run -q -e DESK_PORT="$DESK_PORT" --summary-export=repeat-summary.json tests/load.js
      fi
      return
    fi
    sleep 1
  done
  cat forward.log
  return 1
}
case "${1:-help}" in
  all)
    cluster
    verify
    failures=()
    bash watchdesk.sh metrics || failures+=(metrics)
    bash watchdesk.sh ingress
    bash ops/release.sh
    bash watchdesk.sh monitor || failures+=(monitor)
    status
    if ((${#failures[@]})); then
      echo "App passed. Retry these phases individually: ${failures[*]}" >&2
      exit 1
    fi
    echo 'Ready. Run bash watchdesk.sh open in a dedicated terminal.'
    ;;
  cluster|verify|monitor|metrics|ingress|status) "$1" ;;
  deploy) bash ops/release.sh ;;
  load|hpa) load_test "$1" ;;
  logs) exec bash ops/logs.sh ;;
  open)
    kubectl --context minikube -n watchdesk port-forward --address 127.0.0.1 svc/desk 8080:80 &
    app_pid=$!
    trap 'kill "$app_pid" "${monitor_pid:-}" 2>/dev/null || true' EXIT
    if deskctl get deployment observe >/dev/null 2>&1; then
      kubectl --context minikube -n watchdesk port-forward --address 127.0.0.1 deploy/observe 3000:3000 9090:9090 &
      monitor_pid=$!
    fi
    wait "$app_pid"
    ;;
  rollback)
    if [[ ! ${2:-} =~ ^[1-9][0-9]*$ ]]; then helm history desk -n watchdesk; exit 0; fi
    helm rollback desk "$2" -n watchdesk --wait --timeout 4m
    ;;
  register) gitlab-runner register --executor shell ;;
  runner) cd "$HOME"; exec gitlab-runner run ;;
  *) echo 'Usage: bash watchdesk.sh all|cluster|verify|metrics|deploy|monitor|ingress|status|open|logs|load|hpa|rollback [revision]|register|runner' ;;
esac
