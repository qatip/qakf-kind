param([switch]$StartDocker)
. "$PSScriptRoot/Common.ps1"
& "$PSScriptRoot/Test-Prerequisites.ps1" -StartDocker:$StartDocker
$env:KIND_EXPERIMENTAL_PROVIDER = 'docker'
$clusters = @(Invoke-Native kind @('get','clusters'))
if ($clusters -notcontains 'qakf') {
    foreach ($port in @(8080,8088)) {
        $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,$port)
        try { $listener.Start() } catch { throw "Port $port is unavailable." } finally { $listener.Stop() }
    }
    Invoke-Native kind @('create','cluster','--name','qakf','--config',"$PSScriptRoot/kind-config.yaml",'--wait','5m')
}
if (-not ((Invoke-Native docker @('port','qakf-worker','30081/tcp')) -match '127.0.0.1:8088')) { throw 'Existing cluster lacks required ingress mapping. Reset the qakf cluster before proceeding.' }
Invoke-Native kubectl @('config','use-context','kind-qakf')
Assert-Qakf
Invoke-Native kubectl @('--context','kind-qakf','wait','--for=condition=Ready','nodes','--all','--timeout=180s')
foreach ($image in Get-Content "$PSScriptRoot/images.txt") {
    Invoke-Native docker @('pull',$image)
    Invoke-Native kind @('load','docker-image',$image,'--name','qakf')
}
Invoke-Native docker @('build','-t','qakf/kubectl:v1.35.0','-f',"$PSScriptRoot/Dockerfile.kubectl",$PSScriptRoot)
Invoke-Native kind @('load','docker-image','qakf/kubectl:v1.35.0','--name','qakf')
Invoke-Native kubectl @('--context','kind-qakf','apply','-f',"$PSScriptRoot/http-probe.yaml")
Invoke-Native kubectl @('--context','kind-qakf','-n','qakf-tools','wait','--for=condition=Ready','pod/http-probe','--timeout=180s')
& "$PSScriptRoot/Test-QAKF.ps1"
