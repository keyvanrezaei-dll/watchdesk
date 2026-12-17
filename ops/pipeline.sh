#!/bin/bash
set -euo pipefail
bash watchdesk.sh verify
bash watchdesk.sh deploy
bash watchdesk.sh status
