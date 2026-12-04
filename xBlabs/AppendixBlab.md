# Appendix B - Troubleshooting

> KIND edition: run from the repository root in PowerShell 7, after Lab 0. Run `kubectl config current-context` and ensure it is `kind-qakf`. Example IPs, pod names and output are illustrative. Use your own generated names. Keep manifests you create in the repository root. For internal HTTP requests use `Invoke-QakfHttp` (loaded in Lab 0); for host requests use `curl.exe`.

## B.1 - Install the metrics server

Understanding resource utilisation is an important part of troubleshooting. Most managed Kubernetes services come with the `Metrics Server` already installed, but we're going to manually install it in our cluster.

1. Create the appropriate objects. We're going to use `kubectl create` and pass it a github URL: `https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml` 

<details><summary>show command</summary>
<p>

```powershell
kubectl create -f  https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

</p>
</details>
<br/>

Example output (different versions may create different objects):

```
serviceaccount/metrics-server created
clusterrole.rbac.authorization.k8s.io/system:aggregated-metrics-reader created
clusterrole.rbac.authorization.k8s.io/system:metrics-server created
rolebinding.rbac.authorization.k8s.io/metrics-server-auth-reader created
clusterrolebinding.rbac.authorization.k8s.io/metrics-server:system:auth-delegator created
clusterrolebinding.rbac.authorization.k8s.io/system:metrics-server created
service/metrics-server created
deployment.apps/metrics-server created
apiservice.apiregistration.k8s.io/v1beta1.metrics.k8s.io created
```

<br/>

2. It will be a minute or two before the metrics get popluated, but once they have, view pod metrics from all namespaces and node metrics. Use the `kubectl top` command. Which pod(s) are consuming the most resources? Which node is the busiest?

<details><summary>show command</summary>
<p>

```powershell
kubectl top pods --all-namespaces
kubectl top nodes
```

</p>
</details>
<br/>

## B.2 - Explore cluster resources with a local UI (deferred dashboard replacement)

The original dashboard chart and unrestricted cluster-admin binding are not carried forward. For this prototype use VS Code Kubernetes extension (optional), with the kind-qakf context, or `kubectl get`, `describe`, `logs` and `top`. A tested dashboard replacement is a release gate.

## B.3 - OPTIONAL - troubleshoot a broken YAMLfest

In the "starters" directory of this repo there is a file named "AppendixB_brokendeploy.yaml". It's a YAMLfest for a deployment that would have worked several years ago when deployment objects were first being added to Kubernetes.

Copy it into your home directory and try to `create` the deployment. It won't work initially.

Your optional task is to read the errors from the command line and make changes to the YAMLfest so that the deployment will succeed. You will need to make several changes to the file.
