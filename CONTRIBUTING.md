# Contributing

Use a short branch and describe the operational problem. Run make lint test and make build when Docker is available. For chart changes run helm lint chart, then compare helm template desk chart with manifests.yaml. Include the expected failure mode and recovery procedure. Keep synthetic fixtures small. Do not overwrite recorded measurements with a different workload. Use a new evidence directory and describe the environment.
