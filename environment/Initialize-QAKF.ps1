param([switch]$StartDocker)
. "$PSScriptRoot/Common.ps1"
& "$PSScriptRoot/Test-Prerequisites.ps1" -StartDocker:$StartDocker
$env:KIND_EXPERIMENTAL_PROVIDER = 'docker'

function Import-QakfImage {
    param([string]$Image)
    $tempArchive = Join-Path ([System.IO.Path]::GetTempPath()) ("qakf-" + [guid]::NewGuid().ToString('N') + '.tar')
    try {
        Invoke-Native docker @('image','save','--platform','linux/amd64','-o',$tempArchive,$Image)
        Invoke-Native kind @('load','image-archive',$tempArchive,'--name','qakf')
    } finally {
        if (Test-Path -LiteralPath $tempArchive) { Remove-Item -LiteralPath $tempArchive -Force }
    }
}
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
# Restore the course-owned archive; never pull the original QA applications.
$archive = Join-Path $PSScriptRoot '../images/qakf-applications-v2.tar'
$checksums = Join-Path $PSScriptRoot '../images/SHA256SUMS.txt'
if (-not (Test-Path -LiteralPath $archive -PathType Leaf)) { throw "Missing application archive: $archive" }
if (-not (Test-Path -LiteralPath $checksums -PathType Leaf)) { throw "Missing checksum file: $checksums" }
$entries = @(Get-Content -LiteralPath $checksums | Where-Object { $_ -match '^([a-fA-F0-9]{64})\s+qakf-applications-v2\.tar\s*$' })
if ($entries.Count -ne 1) { throw 'Expected exactly one SHA256 entry for qakf-applications-v2.tar.' }
$expected = ($entries[0] -split '\s+')[0]
$actual = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash
if ($actual -ne $expected) { throw 'Application archive checksum mismatch.' }
Write-Host 'Application archive checksum verified.'
Invoke-Native docker @('image','load','-i',$archive)
$applicationImages = @(
    'qakf/sbe:v1',
    'qakf/sbe:v2',
    'qakf/sfe:v1'
)
foreach ($image in $applicationImages) {
    Invoke-Native docker @('image','inspect','--format','{{.Id}}',$image)
}
Invoke-Native kind @('load','image-archive',$archive,'--name','qakf')
Write-Host 'Archived QA application images loaded into KIND.'
foreach ($image in Get-Content "$PSScriptRoot/images.txt") {
    $image = $image.Trim()
    if (-not $image -or $image.StartsWith('#') -or $image -in $applicationImages) { continue }
    Invoke-Native docker @('pull','--platform','linux/amd64',$image)
    Import-QakfImage -Image $image
}
Invoke-Native docker @('build','--platform','linux/amd64','-t','qakf/kubectl:v1.35.0','-f',"$PSScriptRoot/Dockerfile.kubectl",$PSScriptRoot)
Import-QakfImage -Image 'qakf/kubectl:v1.35.0'
Invoke-Native kubectl @('--context','kind-qakf','apply','-f',"$PSScriptRoot/http-probe.yaml")
Invoke-Native kubectl @('--context','kind-qakf','-n','qakf-tools','wait','--for=condition=Ready','pod/http-probe','--timeout=180s')
& "$PSScriptRoot/Test-QAKF.ps1"
