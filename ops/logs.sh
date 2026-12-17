#!/bin/bash
# Follow new replicas and write prefixed application logs to the Ubuntu journal.
set -u
declare -A streams
trap 'jobs -pr | xargs -r kill' EXIT
k(){ kubectl --context minikube -n watchdesk "$@"; }
while true; do
  for pod in $(k get pods -l app=desk --field-selector=status.phase=Running -o name); do
    if [[ -z ${streams[$pod]:-} ]] || ! kill -0 "${streams[$pod]}" 2>/dev/null; then
      k logs -f --prefix --timestamps --since=10s "$pod" | systemd-cat -t watchdesk &
      streams[$pod]=$!
    fi
  done
  sleep 5
done
