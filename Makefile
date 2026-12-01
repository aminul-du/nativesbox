SHELL := /usr/bin/env bash
.DEFAULT_GOAL := help

VENV_DIR := $(HOME)/.venvs/nativesbox
VENV_PIP := $(VENV_DIR)/bin/pip
VENV_UVICORN := $(VENV_DIR)/bin/uvicorn
VENV_PYTHON := $(VENV_DIR)/bin/python

.PHONY: help certs verify vendor local-up mcp-run model-run test-e2e

help:
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-18s\033[0m %s\n", $$1, $$2}'

certs: ## Generate local certs in ./.local-certs
	./scripts/gen-local-certs.sh ./.local-certs

vendor: ## Vendor Go modules and Python wheelhouse for offline/native builds
	mkdir -p vendor/python
	if command -v go >/dev/null 2>&1; then \
		(cd planes/aiops/webrtc-gateway && go mod tidy && go mod vendor); \
	fi
	if [ -x "$(VENV_PIP)" ]; then \
		rm -rf vendor/python/* && "$(VENV_PIP)" download --dest vendor/python fastapi uvicorn pydantic; \
	fi

verify: ## Run local verification checks
	./scripts/verify-all.sh

local-up: certs ## Run local NativeSBox check & validate MCP Hub, Model Gateway & WebRTC gateway
	./deploy/local/bootstrap.sh

mcp-run: ## Run MCP AIOps Hub locally on 127.0.0.1:8085
	PYTHONPATH=planes/aiops/mcp-aiops-hub $(VENV_UVICORN) server:app --host 127.0.0.1 --port 8085

model-run: ## Run AI Core Model Gateway locally on 127.0.0.1:8090
	PYTHONPATH=planes/ai-core/model-gateway $(VENV_UVICORN) server:app --host 127.0.0.1 --port 8090

test-e2e: ## Run end-to-end tests for MCP Hub and AI Core Model Gateway
	$(VENV_PYTHON) tests/e2e/test_aiops_planes.py
