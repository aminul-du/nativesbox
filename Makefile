SHELL := /usr/bin/env bash
.DEFAULT_GOAL := help

.PHONY: help certs verify local-up

help:
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-18s\033[0m %s\n", $$1, $$2}'

certs: ## Generate local certs in ./.local-certs
	./scripts/gen-local-certs.sh ./.local-certs

verify: ## Run local verification checks
	./scripts/verify-all.sh

local-up: certs ## Start local NativeSBox MCP Hub + Pion WebRTC WebTerminal
	./deploy/local/bootstrap.sh
