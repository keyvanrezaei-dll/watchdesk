#!/usr/bin/env bash
set -euo pipefail
expected=$1
temp=$(mktemp tests/.ingress-XXXXXXXX.js)
kubectl --context minikube -n watchdesk port-forward --address 127.0.0.1 svc/edge-nginx-ingress-controller :80 >ingress-forward.log 2>&1 &
forward=$!
trap 'kill "$forward" 2>/dev/null || true; rm -f "$temp"' EXIT
for attempt in {1..45}; do
  if ! kill -0 "$forward" 2>/dev/null; then cat ingress-forward.log; exit 1; fi
  port=$(sed -nE 's/^Forwarding from 127[.]0[.]0[.]1:([0-9]+) .*/\1/p' ingress-forward.log)
  if [[ "$port" =~ ^[0-9]+$ ]]; then
    if curl --max-time 3 -fsS -H 'Host: desk.test' "http://127.0.0.1:$port/ready" |
      python3 -c 'import json,sys; sys.exit(json.load(sys.stdin).get("version")!=sys.argv[1])' "$expected" 2>/dev/null; then
      sed "s/127[.]0[.]0[.]1:8888/127.0.0.1:$port/g" tests/ingress-load.js > "$temp"
      k6 run -q --summary-export=ingress-ci.json "$temp"
      exit 0
    fi
  fi
  sleep 1
done
echo 'NGINX failed readiness or version check' >&2
exit 1
