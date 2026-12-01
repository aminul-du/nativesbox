SHELL := /usr/bin/env bash
.DEFAULT_GOAL := help

.PHONY: help certs verify local-up mcp-run

help:
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-18s\033[0m %s\n", $$1, $$2}'

certs: ## Generate local certs in ./.local-certs
	./scripts/gen-local-certs.sh ./.local-certs

verify: ## Run local verification checks
	./scripts/verify-all.sh

local-up: certs ## Run local NativeSBox check & validate MCP Hub + WebRTC gateway
	./deploy/local/bootstrap.sh

mcp-run: ## Run MCP AIOps Hub locally on 127.0.0.1:8085 (requires fastapi & uvicorn)
	uvicorn planes.aiops.mcp-aiops-hub.server:app --host 127.0.0.1 --port 8085
