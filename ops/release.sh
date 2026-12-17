#!/usr/bin/env bash
set -euo pipefail
export HELM_KUBECONTEXT=minikube
exec 9>"$HOME/.watchdesk-release.lock"
flock -w 900 9
k(){ kubectl --context minikube -n watchdesk "$@"; }
v=${CI_COMMIT_SHA:-dev-$(date +%s)}
image=watchdesk:$v
minikube -p minikube status
helm lint chart
docker build -t "$image" .
minikube -p minikube image load "$image"
history=$(helm list -n watchdesk --deployed -f '^desk$' -o json)
old=$(python3 -c 'import json,sys; print(next((r["revision"] for r in json.load(sys.stdin)), ""))' <<<"$history")
helm upgrade --install desk chart -n watchdesk --set-string image="$image",version="$v" --atomic --timeout 4m --history-max 5
cleanup(){
  result=$?
  trap - EXIT
  if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; fi
  if ((result)); then
    k get pods || true
    if [[ -n "$old" ]]; then
      helm rollback desk "$old" -n watchdesk --wait --timeout 4m
    else
      k delete hpa desk --ignore-not-found
      k scale deployment desk --replicas=0
    fi
  fi
  exit "$result"
}
trap cleanup EXIT
if [[ $(k get deployment desk -o jsonpath="{.spec.replicas}") == 0 ]]; then
  k scale deployment desk --replicas=1
fi
k rollout status deployment/desk --timeout=120s
kubectl --context minikube -n watchdesk port-forward --address 127.0.0.1 svc/desk :80 >forward.log 2>&1 &
pid=$!
for i in {1..30}; do
  kill -0 "$pid"
  DESK_PORT=$(sed -nE 's/^Forwarding from 127[.]0[.]0[.]1:([0-9]+) .*/\1/p' forward.log)
    export DESK_PORT
    if [[ "$DESK_PORT" =~ ^[0-9]+$ ]] && curl -fsS "http://127.0.0.1:$DESK_PORT/ready"; then break; fi
  sleep 1
done
kill -0 "$pid"
[[ "$DESK_PORT" =~ ^[0-9]+$ ]]
python3 tests/smoke.py "$v"
k6 run -q -e DESK_PORT="$DESK_PORT" --summary-export=summary.json tests/load.js
bash ops/ingress-gate.sh "$v"
