#!/usr/bin/env bash
# Exercise Helm's atomic recovery without changing the image or touching the volume.
set -euo pipefail
export HELM_KUBECONTEXT=minikube
k(){ kubectl --context minikube -n watchdesk "$@"; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
revision(){ helm list -n watchdesk -f '^desk$' -o json | python3 -c 'import json,sys;print(json.load(sys.stdin)[0]["revision"])'; }
k rollout status deploy/desk --timeout=90s
old=$(revision)
helm get manifest desk -n watchdesk >"$tmp/good"
cp -r chart "$tmp/chart"
sed -i 's|path: /ready,|path: /intentionally-unready,|' "$tmp"/chart/templates/*.yaml
grep -q intentionally-unready "$tmp"/chart/templates/*.yaml
if helm upgrade desk "$tmp/chart" -n watchdesk --reuse-values --atomic --timeout 60s; then
  helm rollback desk "$old" -n watchdesk --wait
  exit 1
fi
[[ $(revision) == "$((old+2))" ]]
helm history desk -n watchdesk -o json | python3 -c 'import sys,json; h=json.load(sys.stdin); assert h[-2]["status"]=="failed" and h[-1]["status"]=="deployed" and "Rollback" in h[-1]["description"]'
helm get manifest desk -n watchdesk | cmp "$tmp/good" -
k rollout status deploy/desk --timeout=90s
echo "Atomic recovery verified from revision $old"
