. "$PSScriptRoot/Common.ps1"
Assert-Qakf
Invoke-Native kubectl @('--context','kind-qakf','apply','-f','https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml')
# Training-only: KIND kubelet serving certificates are not trusted by metrics-server by default.
Invoke-Native kubectl @('--context','kind-qakf','-n','kube-system','patch','deployment','metrics-server','--type=json','-p','[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]')
Invoke-Native kubectl @('--context','kind-qakf','-n','kube-system','rollout','status','deployment/metrics-server','--timeout=180s')
