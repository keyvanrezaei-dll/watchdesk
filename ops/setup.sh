#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash watchdesk.sh cluster
bash watchdesk.sh metrics
bash watchdesk.sh monitor
bash watchdesk.sh ingress
