variable "environment" {
  description = "Target deployment environment (dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "runtime_sandbox" {
  description = "Isolated container runtime class (kata-qemu, runsc, runc)"
  type        = string
  default     = "kata-qemu"

  validation {
    condition     = contains(["kata-qemu", "runsc", "runc"], var.runtime_sandbox)
    error_message = "runtime_sandbox must be kata-qemu, runsc, or runc."
  }
}

variable "owner_identity" {
  description = "Owner / work identity tag for Hack23-style resource governance"
  type        = string
  default     = "aminul-du@shorborno.ai"
}
