terraform {
  required_version = ">= 1.9.0"
}

locals {
  common_tags = {
    Project     = "nativesbox"
    Environment = var.environment
    Sandbox     = var.runtime_sandbox
    Owner       = var.owner_identity
    Hardening   = "hack23-baseline"
  }
}

output "nativesbox_governance_plan" {
  description = "Validated NativeSBox deployment governance metadata"
  value = {
    tags       = local.common_tags
    namespaces = ["ai-core", "aiops-plane"]
    controls   = ["pod-security-restricted", "cilium-network-policy", "tetragon-ebpf", "spiffe-spire"]
  }
}
