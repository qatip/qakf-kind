# Lab 0 – Establish the KIND training cluster
Open PowerShell 7 in VS Code in the extracted repository root.
```powershell
./environment/Test-Prerequisites.ps1 -StartDocker
./environment/Initialize-QAKF.ps1 -StartDocker
. ./environment/Use-QAKF.ps1
kubectl config current-context
kubectl get nodes -o wide
kubectl get pods -A
kind get clusters
docker ps
```
Expect kind-qakf context; qakf-control-plane, qakf-worker, qakf-worker2 Ready. The nodes are Docker containers, and each has its own container runtime. The setup preloads lab images and builds a shell-capable kubectl image for RBAC. If setup fails, do not start labs. Resolve registry/proxy/port errors first.

The `Invoke-QakfHttp` PowerShell function runs curl in a dedicated cluster pod, not on Windows. It is suitable for Pod IPs and ClusterIP Services and for NetworkPolicy tests. Reload `. ./environment/Use-QAKF.ps1` in each new lab terminal. Windows browser traffic instead uses port forwarding or mapped NodePorts.

Inspect the cluster DNS and validate HTTP in a temporary namespace using the acceptance checklist. To remove the training cluster run `./environment/Reset-QAKF.ps1` (destructive; confirmation required). Recreate with `-Recreate`. No other Docker resources should be removed. Do not reset between normal labs.
