# Security policy

Use synthetic incidents only. This lab defaults to open access without TLS. Optional shared-password login protects cases and events only. There is no rate limiting, individual identity, or TLS termination. Grafana allows anonymous viewing. Keep both on loopback. A Docker-capable runner can control the host. Only trusted maintainers may update delivery hooks, workflow code or protected branches.

Report suspected exposures directly to the repository owner through a private channel. Use GitHub private reporting if enabled. Do not post exploit details, tokens, addresses or screenshots containing incident data in issues. Include affected versions, observed impact and minimal sanitized reproduction steps. Revoke exposed credentials before cleaning history.

Before publishing, inspect staged files and history, rotate local credentials and verify image provenance. Digest pins validate content identity, not signatures. Review Dependabot updates alongside the rendered chart. GitHub checks have read-only repository access and no deployment role. No independent security assessment or vulnerability-free status is claimed.
