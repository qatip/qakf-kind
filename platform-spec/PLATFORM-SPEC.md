# QAKF KIND – Remote Desktop Provisioning Specification

**Specification version:** 0.1

QAKF – Kubernetes Fundamentals \| KIND delivery variant  
Status: Draft for Platform build and pilot acceptance \| Course baseline: v0.2.0

### 1. Purpose and scope

Provide one dedicated Windows remote desktop per delegate and instructor, running a local three-node Kubernetes cluster using KIND on Docker Desktop. No student cloud subscription, external Kubernetes cluster or SSH access is required. The course is not offline.

### 2. Virtual machine requirements

| **Component** | **Provisioning requirement** |
| --- | --- |
| **Operating system** | Windows 11 Pro or Enterprise x64; supported, patched build. English (UK) preferred. |
| **CPU** | 8 vCPU preferred for pilot; 4 vCPU only after workload validation. |
| **RAM** | 16 GB minimum target; 32 GB if pilot indicates pressure. |
| **Disk** | SSD-backed; at least 50 GB free after software installation (100 GB system disk or larger recommended). |
| **Virtualisation** | Nested virtualisation exposed to guest; WSL2 and Virtual Machine Platform enabled. Complete required reboots before delivery. |
| **Docker capacity** | At least 4 logical CPUs and 8 GB available to WSL2/Docker; verify effective allocation. Leave capacity for Windows and VS Code. |
| **Isolation / lifecycle** | One VM per learner; preserve user profile, repo, WSL/Docker data and cluster across reconnects and course days. Reset only between cohorts or on explicit recovery. |

### 3. Platform release gates

Confirm the hypervisor and VM type support nested virtualisation. Docker documents virtual desktop support for Business customers on supported platforms; confirm entitlement and support status, including persistence model, before rolling out. No Docker Offload is assumed. Validate remote desktop access from the actual delegate network.

## Software and configuration

### 4. Fixed software baseline

| **Software** | **Required version / configuration** |
| --- | --- |
| **Docker Desktop** | 4.101.0 (Windows x64) – proposed fixed pilot version. |
| **Docker Engine** | 29.10.1 bundled with Desktop; verify server version. |
| **KIND** | v0.31.0, Windows amd64. |
| **Kubernetes** | v1.35.0; exact kindest/node image digest in environment/kind-config.yaml. |
| **kubectl** | v1.35.0 proposed exact client version. |
| **Helm** | Helm 3; exact patch to be recorded after pilot. |
| **PowerShell** | PowerShell 7; supported patch to be recorded after pilot. Default VS Code terminal: pwsh. |
| **Git, VS Code, browser** | Git for Windows, VS Code with Markdown preview, Edge or Chrome. Include curl.exe. Record exact installed builds. |
| **WSL2** | Supported WSL2 version; record exact version and kernel after pilot. |

Use approved version-specific installers, not unpinned winget installs. Archive installers and checksums. Do not change the Docker version during a cohort; security updates require review and regression testing. The above baseline is proposed, not yet approved.

### 5. Docker Desktop configuration

Use local WSL2 backend, Linux containers and containerd image store. Disable integrated Kubernetes and Resource Saver for the course. Suppress automatic updates using supported organisational settings; avoid blocking security maintenance indefinitely. Complete first-run prompts and licensing arrangements before training. Docker must be usable from the actual student account without UAC or administrator credentials.

Docker access grants substantial control of the training VM. Use isolated disposable VMs; no corporate secrets or shared production credentials. Confirm privileged KIND node containers are permitted by endpoint and Docker isolation policies; do not weaken organisation-wide security controls.

### 6. Course repository

Clone the approved commit into C:\qakf-kind, writable by the delegate. Create a desktop shortcut to open that folder in VS Code. Record commit SHA; do not automatically pull main during class. Use public repository access or an approved distribution ZIP.

```powershell
git clone https://github.com/qatip/qakf-kind.git C:\qakf-kind
```

## Connectivity and acceptance

### 7. Network and firewall requirements

Provide outbound HTTPS (TCP 443) and DNS from Windows, WSL2, Docker builds and KIND pods. Permit registry authentication and CDN/redirect endpoints as required by these services. Configure approved proxies and trusted CA certificates at each layer; do not disable TLS validation.

| **Destination / port** | **Purpose** |
| --- | --- |
| **GitHub / release assets** | Course clone, metrics-server, chart dependencies; Appendix A fork (optional). |
| **Docker Hub / auth / CDN** | KIND node image and general lab images. |
| **GitHub course repository** | Archived QA application images supplied with the lab files. |
| **registry.k8s.io / dl.k8s.io** | Kubernetes add-ons, kubectl build and checksums. |
| **traefik.github.io / chart sources** | Ingress chart and image; Alpine package mirrors for local build. Include registry.k8s.io git-sync for Appendix A. |
| **Local TCP 8080, 8088** | Reserved for fixed NodePort mappings; bind loopback only. |
| **Local TCP 8081–8085** | Reserved for lab port forwarding. Allow local dynamically assigned API port; no external inbound Kubernetes access. |

Validate dev.localhost and other lab hostnames from the VM browser. Ensure internal cluster DNS, pod and service traffic work without proxy interception. Test real image pulls; a hostname list alone is not sufficient.

### 8. Provisioning and acceptance sequence

Platform: install and configure tools; reboot; log in as a representative student; start Docker, confirm Linux engine and versions; clone approved course commit. Run the following in PowerShell 7 from the repo root:

```powershell
docker desktop version
docker version
wsl --version
.\environment\Test-Prerequisites.ps1 -StartDocker
.\environment\Initialize-QAKF.ps1 -StartDocker
.\environment\Test-QAKF.ps1
```

Pass: three Ready nodes, kind-qakf context, healthy CoreDNS, working in-cluster HTTP probe, successful image pulls/build, both port mappings, and no admin prompts. Instructor then executes ACCEPTANCE.md (all labs, recovery and reset). Remove pilot cluster using Reset-QAKF.ps1 before capturing a clean student baseline; students create their cluster in Lab 0.

## Handover and release control

### 9. Platform handover checklist

- [ ] Confirm remote desktop login, browser and VS Code access from a representative corporate endpoint.
- [ ] Confirm nested virtualisation, WSL2, Docker licensing and supported persistence model.
- [ ] Record VM SKU, Windows build, WSL/kernel, all CLI versions and Docker settings.
- [ ] Capture installer checksums, repository commit SHA and pilot logs.
- [ ] Verify student account can start Docker, create/delete KIND cluster and write course files without elevation.
- [ ] Validate network access, proxy/CA trust, registry pulls and all required localhost ports.
- [ ] Verify disconnect/reconnect and reboot preserve the course workspace and cluster state; start Docker again as necessary.
- [ ] Confirm instructor acceptance of full sequential lab run and recovery tests before cohort release.
### 10. Ownership and open decisions

| **Owner** | **Responsibility** |
| --- | --- |
| **Platform team** | VM image, licensing, nested virtualisation, software install, endpoint policy, network and remote access, persistence, capacity and support. |
| **Course developer** | Repository contents, pinned node image, lab scripts, full lab acceptance, exact remaining version pins. |
| **Joint release gate** | Approve tested VM image and commit; document deviations. No release while critical checks fail. |

Outstanding: Docker Desktop 4.101.0 / Engine 29.10.1 compatibility with KIND remains untested. Helm, WSL, PowerShell and other tool patch versions require recording. Traefik chart, metrics-server release and mutable image tags require pinning after pilot. Existing prerequisite script reports versions but does not enforce the proposed baseline. The current package is not a fully validated release.

### 11. Reference material

QAKF-KIND v0.2.0: [SETUP.md](SETUP.md), [Lab0.md](Lab0.md), [ACCEPTANCE.md](ACCEPTANCE.md) and [environment scripts](environment/) (local development package).

Course repository: https://github.com/qatip/qakf-kind.git

Docker release notes: https://docs.docker.com/desktop/release-notes/#41010

Docker VM/VDI support: https://docs.docker.com/desktop/setup/vm-vdi/

Windows installation: https://docs.docker.com/desktop/setup/install/windows-install/

Docker settings: https://docs.docker.com/desktop/settings-and-maintenance/settings/
