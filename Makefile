SHELL := /bin/bash
.PHONY: help test lint build install status logs health load-test open
help:
	@echo "Local: test lint build | Dedicated Minikube: install status logs health load-test open"
test:
	python3 -m unittest discover -s tests -p unit.py
	PYTHONPATH=. python3 tests/integration.py
	bash tests/rollback.sh
lint:
	@for f in watchdesk.sh ops/*.sh tests/*.sh ops/post-receive; do bash -n "$$f" || exit 1; done
	python3 scripts/check.py
build:
	docker build -t watchdesk:local .
install:
	bash watchdesk.sh all
status logs open:
	bash watchdesk.sh $@
health:
	kubectl --context minikube get --raw=/readyz
	kubectl --context minikube -n watchdesk rollout status deploy/desk --timeout=60s
load-test:
	bash tests/live.sh
