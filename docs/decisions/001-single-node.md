# ADR 001 · One node and one incident database

**Status** Accepted for isolated labs

The learning goal is to observe releases, traffic movement and recovery on a single host. A Docker-backed Minikube profile keeps the Kubernetes control plane local. Loading the image directly avoids registry write credentials. A second node would need its own image distribution strategy.

SQLite WAL permits concurrent readers alongside a writer. The single-node volume allows replicas to see the same case history. ReadWriteOnce constrains node attachment and does not serialize application writes. Separate processes rely on SQLite locking. More replicas cannot provide independent failure domains.

Revisit this choice when write latency, independent node failure or off-host recovery becomes a requirement. Measure lock waits and trial a managed relational database before increasing replica limits.
