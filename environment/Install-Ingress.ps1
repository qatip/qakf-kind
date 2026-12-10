. "$PSScriptRoot/Common.ps1"
Assert-Qakf
Invoke-Native helm @('repo','add','traefik','https://traefik.github.io/charts','--force-update')
Invoke-Native helm @('repo','update','traefik')
Invoke-Native helm @('upgrade','--install','traefik','traefik/traefik','--kube-context','kind-qakf','--namespace','traefik','--create-namespace','--set','service.spec.type=NodePort','--set','ports.web.nodePort=30081','--wait','--timeout','5m')
Invoke-Native kubectl @('--context','kind-qakf','-n','traefik','get','svc')
