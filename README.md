![WatchDesk](assets/branding/banner.png)

# WatchDesk

A small SOC incident queue for testing what happens when a Kubernetes release fails while operators still need access to cases.

[![Checks](https://github.com/keyvanrezaei-dll/watchdesk/actions/workflows/checks.yml/badge.svg)](https://github.com/keyvanrezaei-dll/watchdesk/actions/workflows/checks.yml)
![Python](https://img.shields.io/badge/Python-stdlib-2176ff?style=flat-square)
![Kubernetes](https://img.shields.io/badge/Kubernetes-Minikube-2064cd?style=flat-square)
![Helm](https://img.shields.io/badge/Helm-v3-2166ce?style=flat-square)
![k6](https://img.shields.io/badge/k6-ingress-007983?style=flat-square)

[Run locally](#quick-start) · [Architecture](docs/architecture.md) · [Operations](docs/operations.md) · [Results](Deployment.md) · [Security](SECURITY.md)

| Ingress test | CPU autoscaling | Recovery drill |
|---|---|---|
| **19,545** reads in 180 s | **1 → 2 → 3 → 2 → 1** pods | **Revision 3** restored revision 1 |
| 4.33 ms p95 · zero HTTP failures | 70% target · 90 s downscale window | Bad readiness probe · manifest compared |

These are [recorded lab observations](evidence/), not a live service guarantee. The load and recovery drills ran separately.

## An incident from open to resolved

[Previous UI recording with two synthetic incidents](assets/demos/incident.gif)

An analyst opens a case, changes its status and checks the event trail. The Python handler records the status and event in one SQLite transaction. The queue is deliberately small so deployment failures are easy to reproduce.

<details>
<summary>Earlier interface and cluster screenshots</summary>

[Queue](assets/screenshots/queue.png) · [Investigation](assets/screenshots/Investigating.png) · [Resolution](assets/screenshots/Resolved.png)

![Grafana dashboard during the recorded workload](assets/screenshots/grafana.png)

![Prometheus target health with private addresses masked](assets/screenshots/targets.png)

The UI recording uses a temporary local database. The dashboards come from the running cluster. The solid block hides identifying labels.

</details>

![Section divider](assets/branding/rule.svg)

## Architecture

![Traffic, telemetry and scaling paths](assets/diagrams/system.svg)

Docker hosts a single Minikube node. Helm manages the app and NGINX releases. Prometheus discovers individual pods through headless DNS. The HPA uses Metrics Server independently of Grafana. On Ubuntu, a systemd service follows pod logs into journald.

**The constraint is shared state.** More HTTP handlers can serve reads, but all writers still contend for one SQLite file. Losing the node takes every replica offline. [Design decisions](docs/decisions/001-single-node.md)

## Quick start

Python 3, Bash and Make are sufficient for the isolated checks. Run from the repository root on Linux.

```bash
make lint test
```

For a local UI with synthetic data, bind only to loopback. This creates a local database. Stop with Ctrl+C.

```bash
HOSTNAME=lab-node python3 -c 'import app; app.init(); app.ThreadingHTTPServer(("127.0.0.1",8080),app.Handler).serve_forever()'
```

Open http://127.0.0.1:8080 and choose **Open workspace**. The default lab permits reads and writes without a password. Keep it on loopback. The dashboard counts the latest 100 incidents, with search and status filters for that window.

### Password-protected local workspace

For a shared lab password, stop the previous process and run this command from the repository root. Enter a unique password of at least 12 characters at the hidden prompt. Use a separate database from any open lab instance.

```bash
DB=private.db python3 -c 'import os,getpass; os.environ["WATCHDESK_PASSWORD"]=getpass.getpass("Workspace password: "); import app; app.init(); app.ThreadingHTTPServer(("127.0.0.1",8080),app.Handler).serve_forever()'
```

Sign in at the same URL. This mode protects the cases and events APIs. Health and metrics remain open. Sessions expire after eight hours. Sign out to revoke the current session. Password changes alone do not invalidate existing sessions. Use HTTPS and set `WATCHDESK_HTTPS=1` for Secure cookies behind a TLS proxy. This is a local lab only. Existing Minikube tests expect open mode.

[Logo](assets/branding/logo.png) · [Social card](assets/branding/social.png) · [Favicon](assets/branding/favicon.png)

<details>
<summary>Deploy to a dedicated Minikube lab</summary>

Read the [prerequisites and side effects](docs/operations.md) first. After installing tools, run:

```bash
make install
make health
make open
```

This changes the default Minikube profile, installs cluster resources, writes a synthetic case and runs load tests. Use separate terminals for persistent forwards and log streams.

</details>

## Delivery and recovery

A local Git hook archives the pushed commit, runs verification, builds an image tagged with the commit and loads it into Minikube. Helm waits for readiness. Smoke tests check the version and exercise real writes. k6 then tests the Service and the ingress path. A failed gate returns to the previous release when available.

- [Local Git and optional GitLab delivery](docs/operations.md#delivery) · [GitLab job definitions](.gitlab-ci.yml)
- [GitHub validation](.github/workflows/checks.yml) builds and tests without cluster credentials.
- [Rollback evidence](evidence/helm-history.txt) documents the live failure drill.

## Performance

![CPU requests and replica counts over time](assets/benchmarks/hpa.svg)

A separate sample of 100 requests reached three replicas **33 / 33 / 34** times. The recorded ingress run averaged 108.54 requests/s. Clients paused between reads. This test did not establish saturation or write capacity.

[Method and percentiles](docs/performance.md) · [Operational report](Deployment.md) · [Raw summaries](evidence/)

## Project map

| Path | Responsibility |
|---|---|
| [app.py](app.py), [index.html](index.html) | HTTP API, SQLite state and operator UI |
| [chart](chart/), [manifests.yaml](manifests.yaml) | Helm templates and checked render |
| [ops](ops/), [watchdesk.sh](watchdesk.sh) | Release, monitoring, runner setup and logging |
| [tests](tests/), [scripts](scripts/) | Smoke, load, rollback and repository checks |

## From SOC to DevOps: Engineering Perspective

A responder needs to answer three questions quickly. Which revision served the request? Which pods received traffic? Did recovery restore the last known configuration? The version endpoint, replica header, pod-prefixed logs and Helm history provide independent evidence. They cannot prove that a database change is reversible. That needs a separate restore drill.

## Next work

1. Exercise backup restoration on a disposable volume and measure recovery time.
2. Measure write contention before considering a client/server database.
3. Add identity, authorization, TLS termination and durable off-node telemetry before shared access.

Maintained by [keyvanrezaei-dll](https://github.com/keyvanrezaei-dll). Use [issues](https://github.com/keyvanrezaei-dll/watchdesk/issues) for sanitized reports. [Contributing](CONTRIBUTING.md) · [Security policy](SECURITY.md) · [Changes](CHANGELOG.md)

No project-wide license has been granted. Third-party components retain their own terms.
