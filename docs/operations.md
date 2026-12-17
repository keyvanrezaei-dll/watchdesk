# Runbook

## Prerequisites

Use a dedicated Ubuntu x86-64 user with Docker access. The reference host had 8 CPUs, about 16 GiB RAM and 155 GiB free initially. The node allocation is 6 CPUs and 10 GiB. Keep headroom for the OS and image layers. The observed free space is not a minimum requirement.

Install Git, Bash, curl, GNU coreutils, Make, Python 3, OpenSSL 3, util-linux, Docker, Minikube, matching kubectl, Helm 3 and k6. The [tested versions](../Deployment.md) are a reference. The metrics setup expects a Docker container named minikube, Linux base64 and the Minikube kubelet certificate layout. Check DNS, registry access and the active context before starting. Never run against an unrelated profile.

Run make install for the complete lab sequence or use these steps from the project root.

```bash
bash watchdesk.sh cluster
bash watchdesk.sh verify
bash watchdesk.sh metrics
bash watchdesk.sh ingress
bash watchdesk.sh deploy
bash watchdesk.sh monitor
make status health
```

The cluster step can create a profile and changes its CPU quota. An existing profile must already have the intended memory. Metrics installs cluster RBAC and an APIService, rotates a serving certificate and restarts the deployment. Do not use the stock metrics addon alongside it. Ingress installs cluster resources and assumes a free nginx class. Deploy writes a synthetic case and generates traffic. Monitoring may need more than four minutes on first start. Check rollout status before retrying.

## Configuration and access

The [example](../.env.example) lists shell variables. No dotenv loader is included. DB selects the SQLite path, VERSION labels probes and HOSTNAME identifies a replica. Helm sets the version and uses /data/desk.db. Keep local data outside Git. The app entry point binds all interfaces, so prefer the loopback command in the README.

Run make open on Ubuntu. Forward the three loopback ports over SSH from a workstation when needed. Stop forwards with Ctrl+C.

| Local port | Check | Meaning |
|---|---|---|
| 8080 | GET /live and /ready | Process version and database access |
| 8080 | GET /cases and /events | Synthetic incident state |
| 3000 | /d/watchdesk/watchdesk | Request rate, errors, mean time, healthy targets |
| 9090 | /targets | One healthy target per ready backend after discovery |

## Delivery

To configure a new local remote from a trusted checkout with a main commit, reserve a fresh path. Never replace an existing hook.

```bash
test ! -e "$HOME/.watchdesk-lab.git" &&
git init --bare -b main "$HOME/.watchdesk-lab.git" &&
install -m755 ops/post-receive "$HOME/.watchdesk-lab.git/hooks/post-receive" &&
git remote add lab "$HOME/.watchdesk-lab.git"
git push lab main
cat "$HOME/watchdesk-runs/$(git rev-parse main)/result"
```

Check the adjacent run.log privately. A failed hook does not undo the push. A new corrective commit triggers a fresh run. Do not push untrusted contributions to this remote.

GitLab CI runs only for a protected default branch and needs a protected shell runner tagged watchdesk. Use a separate clone with a GitLab origin. Review ops/gitlab.sh before use. It can download a runner, register it, install a system service with sudo and push main. Prefer a verified runner installation beforehand. No GitLab pipeline execution is claimed.

## Monitoring and troubleshooting

- Run make logs in the foreground to follow pod streams into journald. On the existing host systemd already runs this collector. Read with journalctl -t watchdesk. Do not start duplicate collectors.
- For an empty dashboard check /api/health, the Prometheus targets, then the Grafana data source. A short rate window needs multiple scrapes.
- For missing CPU values check kubectl top nodes and the metrics APIService. Refresh trust after kubelet certificate changes and before the one-year serving certificate expires. Run the metrics step on the dedicated profile. Never bypass verification.
- For 403 or ImagePullBackOff inspect pod events, registry permissions, proxy policy and the expected digest. Retry with a trusted upstream or mirror only after matching the digest. For local images check the commit tag in minikube image ls.
- If the app cannot open its Python file, verify mode 0644 in the final stage. For database errors check the mount and group permissions. Do not run as root to hide a permissions failure.
- A direct connection to the LAN address should fail. Inspect the loopback forwards and SSH tunnel before changing firewall rules.

## Rollback and storage

Inspect helm history desk -n watchdesk with the minikube context. Run bash watchdesk.sh rollback followed by the chosen revision number to change the release. Keep previous images on the node. The live test bash tests/atomic.sh intentionally creates a failed revision. Run only with a healthy baseline and no concurrent deploys. First-install failure has no previous version. The post-release guard removes the HPA and scales to zero in that case.

For a consistent backup, use SQLite's online backup API from the pod. Save the database in a protected directory outside the checkout. Check space first. This example needs temporary storage equal to the database size inside the mount.

```bash
umask 077
dest=$(mktemp -d "$HOME/desk-backup.XXXXXX")
kubectl --context minikube -n watchdesk exec deploy/desk -- python -c '
import os, sqlite3, tempfile, sys, shutil
with tempfile.TemporaryDirectory(dir="/data") as d:
    path = d + "/snapshot"
    out = sqlite3.connect(path)
    sqlite3.connect(os.environ["DB"]).backup(out)
    out.close()
    with open(path, "rb") as src:
        shutil.copyfileobj(src, sys.stdout.buffer)
' > "$dest/desk.db" &&
python3 -c 'import sqlite3,sys; assert sqlite3.connect(sys.argv[1]).execute("pragma integrity_check").fetchone()==("ok",)' "$dest/desk.db"
```

Verify case counts, encrypt a separate off-host copy and rehearse restoration in a new volume. Stop all writers and suspend autoscaling before any real cutover. Keep the original claim untouched until the restored app passes readiness and read checks. Helm rollback cannot undo writes. The restore procedure remains untested.
