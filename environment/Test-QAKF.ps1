. "$PSScriptRoot/Common.ps1"
Assert-Qakf
$k = @('--context','kind-qakf')
Invoke-Native kubectl ($k + @('get','nodes','-o','wide'))
Invoke-Native kubectl ($k + @('wait','--for=condition=Ready','nodes','--all','--timeout=120s'))
Invoke-Native kubectl ($k + @('get','pods','-A'))
Invoke-Native kubectl ($k + @('get','storageclass'))
Invoke-Native kubectl ($k + @('rollout','status','deployment/coredns','-n','kube-system','--timeout=120s'))
$ns = 'qakf-smoke-' + ([guid]::NewGuid().ToString('N').Substring(0,8))
Invoke-Native kubectl ($k + @('create','namespace',$ns))
try {
    Invoke-Native kubectl ($k + @('-n',$ns,'create','deployment','web','--image=docker.io/library/nginx:1.28'))
    Invoke-Native kubectl ($k + @('-n',$ns,'rollout','status','deployment/web','--timeout=120s'))
    Invoke-Native kubectl ($k + @('-n',$ns,'expose','deployment','web','--port=80'))
    Invoke-Native kubectl ($k + @('-n',$ns,'run','probe','--image=docker.io/library/busybox:1.37','--restart=Never','--command','--','wget','-qO-','http://web'))
    Invoke-Native kubectl ($k + @('-n',$ns,'wait','--for=jsonpath={.status.phase}=Succeeded','pod/probe','--timeout=120s'))
    Invoke-Native kubectl ($k + @('-n',$ns,'logs','probe'))
    Write-Host 'PASS: scheduling, DNS and ClusterIP HTTP connectivity.'
} finally { Invoke-Native kubectl ($k + @('delete','namespace',$ns,'--wait=true','--timeout=120s')) }
