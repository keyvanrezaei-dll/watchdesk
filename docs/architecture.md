# Architecture and trust boundaries

## Docker network and request lifecycle

```mermaid
flowchart TD
  K[k6 on Ubuntu] -->|HTTP Host desk.test| F[Loopback kubectl forward]
  subgraph Docker network
    subgraph Minikube node
      F -->|80| N[NGINX controller]
      S[desk Service 80] -. endpoint discovery .-> N
      N -->|HTTP 8080| A[Ready API pods]
      A -->|SQLite WAL| V[desk-data PVC]
      A -->|JSON stdout| L[Container logs]
    end
  end
  L -->|kubectl logs| J[Host journal]
```

The browser shortcut forwards the desk Service directly. The ingress gate forwards the controller instead. A Service forward selects a pod and cannot prove load balancing. The NGINX test reads a replica header from each sampled response. Container ports are internal. An SSH tunnel can extend the loopback listeners to an operator workstation.

## Release lifecycle

```mermaid
flowchart LR
 G[Push main] --> H[Local hook]
 H --> T[Lint and test]
 T --> D[Docker build]
 D --> I[Load into node]
 I --> U[Helm atomic upgrade]
 U -->|Ready| S[Smoke and k6]
 U -->|Timeout| R[Helm recovery]
 S -->|Failure| B[Previous revision or stop first release]
 S -->|Pass| P[Record PASS]
```

Git acceptance and release success are separate. The local hook records its result after Git updates the ref. A release lock prevents concurrent local deployments. The optional GitLab release job also uses a resource group.

## Observability dependencies

```mermaid
flowchart TD
  G[Grafana 3000] -->|PromQL| P[Prometheus 9090]
  P -->|DNS every 15s| D[desk-pods headless Service]
  P -->|GET /metrics every 10s| A[API pods]
  H[HPA] --> M[Metrics Server]
  M -->|Verified TLS| K[Kubelet]
  H -->|1 to 4 pods| A
  A -->|JSON| S[Pod stdout]
  S --> F[ops/logs.sh]
  F -->|systemd-cat| J[journald]
```

Grafana and Prometheus share one pod and communicate over loopback. Counters reset on restart. A changing target set can make the sum decrease. Inspect per-pod rates before interpreting a drop as lower traffic. The journal follower can overlap ten seconds of messages on reconnection. It provides operational context, not a deduplicated audit trail.

## Security boundaries

```mermaid
flowchart LR
  W[Operator workstation] -->|SSH| U[Ubuntu user]
  U -->|kubeconfig| K[Cluster API]
  U -->|Docker socket| D[Docker host]
  K -->|port forward| A[Unauthenticated app]
  A -->|UID 10001| V[Writable database mount]
```

Treat Docker access and shell runners as privileged host access. An ordinary application container has no service account token, drops capabilities and mounts a read-only root filesystem. The SQLite directory remains writable. Network policy and tenant isolation have not been established.
