# Watchdesk deployment and performance report

17 December 2026 · Single-node Ubuntu lab · Application commit `a41f30e626e9664d72c2d15897205dc5023f0a65`

## What was measured

The local Git server checked out the pushed commit, ran three unit tests and an HTTP smoke test, built the image, and released it with Helm. The smoke test rejected invalid input and moved a synthetic case through investigation and resolution. The final hook wrote PASS. The tests below came from that commit's run.

| Path | Time | Requests | Requests/s | p95 | Maximum | HTTP failures |
|---|---:|---:|---:|---:|---:|---:|
| Local Python | 25 s | 721 | 28.60 | 2.57 ms | 54.53 ms | 0 |
| Kubernetes Service port-forward | 25 s | 704 | 27.97 | 9.40 ms | 433.38 ms | 0 |
| NGINX controller port-forward | 180 s | 19,545 | 108.54 | 4.33 ms | 34.27 ms | 0 |

The ingress run used a host header of `desk.test`. Six 30-second stages targeted 5, 10, 15, 20, 20 and 0 virtual users. Each user requested the case or event list, checked for HTTP 200 and a JSON array, then paused for 100 ms. All 39,090 checks passed. The release gates required p95 below 300 ms, fewer than 1% failed requests, over 99% successful checks and more than 250 requests.

The paths used different workloads. These figures cannot isolate proxy overhead or predict Internet latency, sustained write capacity or maximum throughput. The laptop was outside the load path. k6 ran on the Ubuntu host.

## Deployment and recovery

- The host reported Ubuntu 22.04.5 LTS, eight CPUs, 15 GiB usable RAM and a 195 GiB root filesystem with 155 GiB free initially. DNS resolved the required registries. The observed filesystem was larger than the proposed 80 GB. The existing Nexus container stayed up. APT removed four unused libraries, libfwupd2, libfwupdplugin5, libgusb2 and libsmbios-c2.
- Docker 29.2.1 runs Minikube 1.39.0 with Kubernetes 1.37.0 and containerd. The profile requested six CPUs but Docker initially had no CPU quota. The deployment now enforces a 600000/100000 CPU quota and 10,737,418,240 bytes of memory. Helm 3.18.6 deployed NGINX chart 2.9.2 and Watchdesk chart 0.1.0.
- The installer stopped when the bundled metrics add-on was replaced. Its default configuration skipped TLS checks. The replacement trusts the kubelet certificate for the node hostname and supplies an explicit serving certificate to the aggregation API. The metrics API returned real CPU and memory readings. Renew the serving certificate before its one-year expiry and refresh trust after node or kubelet certificate changes with `bash watchdesk.sh metrics`.
- The first application image inherited root-only source permissions. The corrected build sets mode 0644 on both runtime files and runs as UID 10001. Helm retained the 1 GiB database claim. A new push passed the pipeline. The monitoring rollout exceeded its initial four-minute watch during downloads and Grafana migrations. Both containers subsequently became Ready.
- Python, NGINX, Prometheus and Grafana were pinned using upstream registry digests. The Rancher Metrics Server mirror matched the Kubernetes manifest digest. Image downloads enforce content digests. This does not establish publisher signatures. No HTTP 403 or ImagePullBackOff was observed in this run. No fault was injected for those cases.
- Prometheus reported healthy per-pod targets. Grafana 12.1.1 returned a healthy database, four Watchdesk dashboard panels and live data through its Prometheus proxy. The enabled systemd service collected pod-prefixed JSON requests from all three application replicas in the host journal. Logs remain on the same host. Monitoring storage is ephemeral.

## Scaling and request distribution

HPA targets 70% of a 100m CPU request, with one to four replicas and a 90-second downscale stabilization window. A separate 100-request sample through NGINX returned replica counts of 33, 33 and 34. This sample excludes k6 traffic and covers the three-replica interval only.

| UTC sample | CPU as % of request | Replicas |
|---|---:|---:|
| 16:40:49 | 16 | 1 |
| 16:41:44 | 123 | 2 |
| 16:42:30 | 100 | 3 |
| 16:45:04 | 1 | 2 |
| 16:45:22 | 1 | 1 |

The autoscaler recorded four successful resizes. Times are observations from a nine-second sampling loop. They do not represent the exact moment a new pod became Ready.

## Controlled rollback

The recovery test changed only the readiness path in a temporary copy of the chart. The candidate returned HTTP 404 for that probe. The original pod remained Ready and a request through NGINX returned the expected application commit during the failed rollout.

Helm timed out after 60 seconds on revision 2 and automatically created revision 3 as a rollback to revision 1. The test checked the failed and deployed history entries, compared the restored manifest byte for byte and waited for the Deployment to roll out. An NGINX request returned the original commit again. The final node, app, ingress and monitoring deployments were Ready. The failed probe was deliberate. The separate post-release rollback branch was tested with mocks only.

## Operating limits and access

The application has no user authentication. Use synthetic data and loopback access. On the server, run `cd ~/watchdesk && bash watchdesk.sh open`. A workstation can forward ports 8080, 3000 and 9090 over SSH. The app shortcut connects directly to the Service. To test the ingress path, forward service `edge-nginx-ingress-controller` port 80 and send the Host header `desk.test`.

The cluster has one node and shares a single SQLite volume. No high availability, backup restoration, reboot recovery or external TLS endpoint was tested. GitLab Runner registration and hosted pipelines remain unverified because project credentials were unavailable. No public repository was created or updated.

Raw k6 summaries, HPA observations, distribution counts, monitoring checks and Helm history accompany this report in the source archive's `evidence/` directory. The main run exercised the ingress gate and an independent sampler. The standalone repeat script `tests/live.sh` was syntax-checked only.
