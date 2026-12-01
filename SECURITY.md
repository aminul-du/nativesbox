# Security Policy & Hardening Baseline

## Identities & Access Boundaries
- **Git & Host Identity:** `aminul-du` (`aminul@aminul-du.com` primary; `aminu-du@shorborno.ai` per-repo via `git-work-identity`) on `SComm-L201676` and WFH unified-VPN endpoints.
- **SSH Authentication:** Ed25519 (`~/.ssh/id_ed25519_github`) with `IdentitiesOnly yes` in `~/.ssh/config`; private keys and `.local-certs/` are excluded via `.gitignore`.

## Sandbox & Runtime Containment
- **Local (`NativeSBox`):** Bubblewrap namespace isolation (`--unshare-user`, `--unshare-pid`, `--unshare-uts`, `--unshare-ipc`, `--unshare-cgroup`, `--unshare-net` by default) with `--clearenv` and read-only system binds.
- **Multi-Cloud / K8s Target:** Decoupled `ai-core` and `aiops-plane` namespaces, Kata Containers 4.0 / gVisor sandboxing, Cilium network segmentation, Tetragon eBPF runtime enforcement, SPIFFE/SPIRE workload identity, and Ed25519 hash-chained audit logging.

## Reporting a Vulnerability
Do not open public issues with exploit details or sensitive credentials. Rotate any exposed key immediately and coordinate remediation directly with the repository maintainers.
