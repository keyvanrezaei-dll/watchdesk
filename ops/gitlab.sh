#!/bin/bash
set -euo pipefail
cd "$HOME/watchdesk"
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
if ! command -v gitlab-runner >/dev/null; then
  tmp=$(mktemp)
  trap 'rm -f "$tmp"' EXIT
  curl -fSL --retry 3 https://s3.dualstack.us-east-1.amazonaws.com/gitlab-runner-downloads/latest/binaries/gitlab-runner-linux-amd64 -o "$tmp"
  install -m755 "$tmp" "$HOME/.local/bin/gitlab-runner"
fi
read -rp 'GitLab URL [https://gitlab.com]: ' base
base=${base:-https://gitlab.com}
[[ "$base" == https://* ]] || exit 1
code=$(curl -sS -o /dev/null -w '%{http_code}' --max-time 20 "${base%/}/api/v4/version")
case "$code" in 401|200) ;; *) echo "GitLab returned HTTP $code"; exit 1;; esac
read -rp 'Empty private project SSH URL (git@host:group/repo.git): ' remote
[[ "$remote" == git@*:* ]] || exit 1
git ls-remote "$remote"
if git remote get-url origin >/dev/null 2>&1; then
  [[ $(git remote get-url origin) == "$remote" ]] || exit 1
else
  git remote add origin "$remote"
fi
dir="$HOME/.config/watchdesk-runner"
mkdir -p -m700 "$dir"
if [[ ! -s "$dir/config.toml" ]]; then
  read -rsp 'Runner authentication token (glrt-...): ' RUNNER_TOKEN
  echo
  export RUNNER_TOKEN
  gitlab-runner register --config "$dir/config.toml" --non-interactive --url "$base" --executor shell --description watchdesk
  unset RUNNER_TOKEN
fi
gitlab-runner verify --config "$dir/config.toml"
sudo tee /etc/systemd/system/watchdesk-runner.service >/dev/null <<UNIT
[Unit]
After=docker.service network-online.target
[Service]
User=$(id -un)
WorkingDirectory=$dir
Environment=PATH=$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:/snap/bin
ExecStart=$(command -v gitlab-runner) run --config $dir/config.toml
Restart=always
RestartSec=10
[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now watchdesk-runner
git push -u origin main
