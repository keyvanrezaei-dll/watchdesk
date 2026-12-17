#!/usr/bin/env bash
# Run after an isolated release, with no competing load or deployments.
set -euo pipefail
export HELM_KUBECONTEXT=minikube
k(){ kubectl --context minikube -n watchdesk "$@"; }
tmp=$(mktemp -d)
trap 'kill ${forward:-} 2>/dev/null || true; rm -rf "$tmp"' EXIT
kubectl --context minikube -n watchdesk port-forward --address 127.0.0.1 svc/edge-nginx-ingress-controller :80 >"$tmp/pf" 2>&1 &
forward=$!
for i in {1..30}; do
  port=$(sed -nE 's/^Forwarding from 127.0.0.1:([0-9]+).*/\1/p' "$tmp/pf")
  [[ $port ]] && break
  sleep 1
done
url="http://127.0.0.1:${port:?}"
request(){ curl -fsS --max-time 4 -H 'Host: desk.test' "$url/$1"; }
version(){ request ready | python3 -c 'import json,sys;print(json.load(sys.stdin)["version"])'; }
before=$(version)
sample(){
  k get hpa desk -o 'custom-columns=NOW:.status.currentReplicas,WANT:.status.desiredReplicas,CPU:.status.currentMetrics[0].resource.current.averageUtilization' --no-headers
}
for i in {1..36}; do
  read -r now want cpu < <(sample)
  echo "$(date -Is) $now $want $cpu"
  [[ $now == 1 && $want == 1 && $cpu =~ ^[0-9]+$ ]] && break
  sleep 10
done
[[ $now == 1 && $want == 1 && $cpu =~ ^[0-9]+$ ]]
sed "s/127.0.0.1:8888/127.0.0.1:$port/" tests/ingress-load.js >"$tmp/test.js"
k6 run -q --summary-export=ingress-report.json "$tmp/test.js" &
load=$!
peak=1
while kill -0 "$load" 2>/dev/null; do
  read -r now want cpu < <(sample)
  echo "$(date -Is) $now $want $cpu"
  if ((now>peak)); then peak=$now; fi
  for i in {1..8}; do
    curl -fsS --max-time 3 -H 'Host: desk.test' -D - -o /dev/null "$url/cases" | awk 'tolower($1)=="x-watchdesk-replica:"{print $2}' >>"$tmp/pods"
  done
  sleep 8
done
wait "$load"
sort "$tmp/pods"|uniq -c
((peak>1 && $(sort -u "$tmp/pods"|wc -l)>1))
for i in {1..40}; do
  read -r now want cpu < <(sample)
  echo "$(date -Is) $now $want $cpu"
  [[ $now == 1 && $want == 1 ]] && break
  sleep 10
done
[[ $now == 1 && $want == 1 && $(version) == "$before" ]]
echo 'Scale-up, distribution and scale-down passed'
