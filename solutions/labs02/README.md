## Lab 2 – Kubernetes Basics (revised; runtime testing pending)

| Task | Solution file | Checkpoint / usage |
|---|---|---|
| 1 | [`02_01_rs.yaml`](02_01_rs.yaml) | `rs.yaml`, reset to SBE v1 before creating the ReplicaSet. |
| 2 | [`02_02_dep.yaml`](02_02_dep.yaml) | `lab2dep.yaml`, HTTPD Deployment `lab02`. |
| 2 | [`02_02_dep2.yaml`](02_02_dep2.yaml) | `lab2dep2.yaml`, nginx Deployment `lab02second`. |
| 3 | [`02_03_lab2backend.yaml`](02_03_lab2backend.yaml) | `lab2backend.yaml`, five SBE v1 replicas, `minReadySeconds: 30`. |
| 4 | [`02_04_lab2frontend.yaml`](02_04_lab2frontend.yaml) | `lab2frontend.yaml`, starter before adding environment variables. |
| 4 | [`02_04_lab2frontend_edited.yaml`](02_04_lab2frontend_edited.yaml) | Completed frontend manifest with `NAMESPACE` Downward API variable. |
| Optional stretch 2 | [`02_04_lab2frontend_stretch.yaml`](02_04_lab2frontend_stretch.yaml) | Frontend with namespace, Pod name and node name variables. |

Both Task 2 examples use `owner: glorfindel`; change this value consistently if you chose a different owner in the lab. Use the edited frontend in both `development` and `production` via the namespace-specific commands in the lab; the manifest deliberately does not specify a namespace. Follow the lab instructions for Services, port forwarding, rolling updates, and cleanup.

