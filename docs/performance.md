# Reading the measurements

The [deployment report](../Deployment.md) documents hardware and traffic paths. The [ingress script](../tests/ingress-load.js) requests lists with a 75/25 split. Every iteration sleeps 100 ms, so offered load depends on response time. The 180-second ramp reached 20 virtual users. A separate curl sampler added traffic outside k6 totals.

| Path | Requests | Mean ms | p50 | p90 | p95 | p99 | HTTP errors |
|---|---:|---:|---:|---:|---:|---:|---:|
| [NGINX](../evidence/ingress-ci.json) | 19,545 | 2.76 | 2.45 | 3.56 | 4.33 | unavailable | 0 |
| [Mac loopback](../evidence/loopback.json) | 400 | 4.25 | 3.81 | 6.69 | 7.56 | 10.70 | 0 |

The second check ran on macOS with a temporary SQLite file, one synthetic case and four Python threads sharing a process with the server. Each paused 50 ms between reads. It sustained 69.96 reads/s for 5.72 s. Nearest-rank latencies include JSON decoding. Combined CPU time was 22.8% of one core and peak process RSS was 80.8 MiB. These cannot estimate pod memory or isolate proxy overhead. The ingress summary did not export p99 or a memory time series.

[CPU samples](../evidence/hpa.txt) show utilization relative to 100m requested per pod. 123% means approximately 123m, not host saturation. The chart spaces observations by sample order. [Scale events](../evidence/events.txt) confirm both directions. Repeat using make load-test only in a quiet dedicated lab. Collect synchronized memory, throttling, database lock waits and p99 next time. A stable read test cannot rule out contention during bursts of writes.
