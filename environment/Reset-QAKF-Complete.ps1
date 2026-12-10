# QAKF - Full training VM container reset
[CmdletBinding()]
param([switch]$Recreate, [switch]$Force)
$ErrorActionPreference = 'Stop'

function Invoke-Checked {
    param([string]$Exe, [string[]]$Arguments)
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Exe $($Arguments -join ' ') failed (exit $LASTEXITCODE)." }
}
function Invoke-Docker {
    param([string[]]$Arguments)
    Invoke-Checked -Exe docker -Arguments (@('--context','desktop-linux') + $Arguments)
}

foreach ($command in @('docker','kind','kubectl','helm')) {
    Get-Command $command -ErrorAction Stop | Out-Null
}
if ($env:DOCKER_HOST -or $env:DOCKER_CONTEXT -and $env:DOCKER_CONTEXT -ne 'desktop-linux') {
    throw 'Docker environment overrides detected. Clear DOCKER_HOST / DOCKER_CONTEXT before resetting.'
}
$endpoint = Invoke-Checked -Exe docker -Arguments @('context','inspect','desktop-linux','--format','{{.Endpoints.docker.Host}}')
if ($endpoint -ne 'npipe:////./pipe/dockerDesktopLinuxEngine') {
    throw "Unexpected Docker endpoint: $endpoint. Reset aborted."
}
$os = Invoke-Docker -Arguments @('info','--format','{{.OSType}}')
if ($os -ne 'linux') { throw 'Start Docker Desktop in Linux container mode.' }
if ($Recreate -and -not (Test-Path "$PSScriptRoot/Initialize-QAKF.ps1")) {
    throw 'Initialize-QAKF.ps1 not found beside this script.'
}
Write-Warning 'This deletes ALL containers, images, volumes, custom networks, build cache and KIND clusters on the local Docker Desktop Linux engine.'
if (-not $Force -and (Read-Host 'Type RESET to continue') -cne 'RESET') { return }

$previousContext = $env:DOCKER_CONTEXT
$previousProvider = $env:KIND_EXPERIMENTAL_PROVIDER
try {
    $env:DOCKER_CONTEXT = 'desktop-linux'
    $env:KIND_EXPERIMENTAL_PROVIDER = 'docker'
    Write-Host 'Deleting KIND clusters...' -ForegroundColor Cyan
    $clusters = @(Invoke-Checked -Exe kind -Arguments @('get','clusters'))
    foreach ($cluster in $clusters) {
        if ($cluster -and $cluster -ne 'No kind clusters found.') {
            Invoke-Checked -Exe kind -Arguments @('delete','cluster','--name',$cluster)
        }
    }
    Write-Host 'Removing residual QAKF kubeconfig entries...' -ForegroundColor Cyan
    $config = Invoke-Checked -Exe kubectl -Arguments @('config','view','-o','json') | Out-String | ConvertFrom-Json
    if ($config.'current-context' -eq 'kind-qakf') {
        Invoke-Checked -Exe kubectl -Arguments @('config','unset','current-context')
    }
    if ('kind-qakf' -in @($config.contexts.name)) {
        Invoke-Checked -Exe kubectl -Arguments @('config','delete-context','kind-qakf')
    }
    if ('kind-qakf' -in @($config.clusters.name)) {
        Invoke-Checked -Exe kubectl -Arguments @('config','delete-cluster','kind-qakf')
    }
    if ('kind-qakf' -in @($config.users.name)) {
        Invoke-Checked -Exe kubectl -Arguments @('config','delete-user','kind-qakf')
    }
    Write-Host 'Removing Traefik Helm repository and cache...' -ForegroundColor Cyan
    $helmSettings = @(Invoke-Checked -Exe helm -Arguments @('env'))
    function Get-HelmPath([string]$Name) {
        $entry = $helmSettings | Where-Object { $_ -match "^$Name=" } | Select-Object -First 1
        if (-not $entry) { throw "Cannot determine Helm setting $Name" }
        $raw = ($entry -split '=',2)[1]
        # Helm env prints quoted paths; Windows output may use literal backslashes.
        $path = $raw.Trim('"')
        if ($path.Contains('\\')) { $path = $path.Replace('\\','\') }
        return $path
    }
    $repoConfig = Get-HelmPath 'HELM_REPOSITORY_CONFIG'
    $repoCache = Get-HelmPath 'HELM_REPOSITORY_CACHE'
    if (Test-Path -LiteralPath $repoConfig -PathType Leaf) {
        # Helm repo remove also clears its cached index; avoid calling it on an empty repository list.
        $repoText = Get-Content -LiteralPath $repoConfig -Raw
        if ($repoText -match '(?m)^\s*(?:-\s*)?name:\s*["'']?traefik["'']?\s*$') {
            Invoke-Checked -Exe helm -Arguments @('repo','remove','traefik')
        }
    }
    if (Test-Path -LiteralPath $repoCache -PathType Container) {
        Get-ChildItem -LiteralPath $repoCache -File -Force | Where-Object { $_.Name -like 'traefik-*' -or $_.Name -like 'traefik-*.tgz' } | Remove-Item -Force
    }
    # Helm may cache downloaded chart archives separately from the repository index.
    $helmCache = Get-HelmPath 'HELM_CACHE_HOME'
    if (Test-Path -LiteralPath $helmCache -PathType Container) {
        Get-ChildItem -LiteralPath $helmCache -Recurse -File -Force -Filter 'traefik-*.tgz' | Remove-Item -Force
    }
    Write-Host 'Removing abandoned QAKF temporary archives...' -ForegroundColor Cyan
    Get-ChildItem -LiteralPath ([System.IO.Path]::GetTempPath()) -File -Force -Filter 'qakf-*.tar' |
        Where-Object { $_.Name -match '^qakf-[0-9a-fA-F]{32}\.tar$' } | Remove-Item -Force
    Write-Host 'Removing all Docker containers...' -ForegroundColor Cyan
    $ids = @(Invoke-Docker -Arguments @('ps','-aq') | Sort-Object -Unique)
    foreach ($id in $ids) { Invoke-Docker -Arguments @('rm','-f','-v',$id) }
    Write-Host 'Removing Docker build cache and unused resources...' -ForegroundColor Cyan
    Invoke-Docker -Arguments @('builder','prune','-a','-f')
    Invoke-Docker -Arguments @('system','prune','-a','-f','--volumes')
    Write-Host 'Removing remaining volumes, including named volumes...' -ForegroundColor Cyan
    foreach ($volume in @(Invoke-Docker -Arguments @('volume','ls','-q'))) {
        Invoke-Docker -Arguments @('volume','rm','-f',$volume)
    }
    Write-Host 'Removing remaining images...' -ForegroundColor Cyan
    foreach ($id in @(Invoke-Docker -Arguments @('image','ls','-aq') | Sort-Object -Unique)) {
        # Removing a parent image can also remove other listed tags/images.
        $remaining = @(Invoke-Docker -Arguments @('image','ls','-aq'))
        if ($id -in $remaining) { Invoke-Docker -Arguments @('image','rm','-f',$id) }
    }
    Invoke-Docker -Arguments @('network','prune','-f')
    Write-Host 'Verifying reset...' -ForegroundColor Cyan
    $containers = @(Invoke-Docker -Arguments @('ps','-aq'))
    $images = @(Invoke-Docker -Arguments @('image','ls','-aq'))
    $volumes = @(Invoke-Docker -Arguments @('volume','ls','-q'))
    $networks = @(Invoke-Docker -Arguments @('network','ls','--format','{{.Name}}') | Where-Object { $_ -notin @('bridge','host','none') })
    $clusters = @(Invoke-Checked -Exe kind -Arguments @('get','clusters') | Where-Object { $_ -and $_ -ne 'No kind clusters found.' })
    if ($containers.Count -or $images.Count -or $volumes.Count -or $networks.Count -or $clusters.Count) {
        throw "Reset incomplete: containers=$($containers.Count), images=$($images.Count), volumes=$($volumes.Count), custom networks=$($networks.Count), clusters=$($clusters.Count)."
    }
    $config = Invoke-Checked -Exe kubectl -Arguments @('config','view','-o','json') | Out-String | ConvertFrom-Json
    if ('kind-qakf' -in @($config.contexts.name) -or 'kind-qakf' -in @($config.clusters.name) -or 'kind-qakf' -in @($config.users.name) -or $config.'current-context' -eq 'kind-qakf') {
        throw 'Residual QAKF kubeconfig entries remain.'
    }
    if ((Test-Path -LiteralPath $repoConfig -PathType Leaf) -and ((Get-Content -LiteralPath $repoConfig -Raw) -match '(?m)^\s*(?:-\s*)?name:\s*["'']?traefik["'']?\s*$')) {
        throw 'Traefik repository remains configured.'
    }
    # Report any host listeners, but never terminate unrelated Windows processes.
    foreach ($port in @(8080,8088)) {
        $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,$port)
        try { $listener.Start() } catch { throw "Port $port is still unavailable. Check the owning Windows process." } finally { $listener.Stop() }
    }
    Invoke-Docker -Arguments @('system','df')
    Write-Host 'FULL QAKF RESET COMPLETE' -ForegroundColor Green
    if ($Recreate) {
        & "$PSScriptRoot/Initialize-QAKF.ps1"
    }
} finally {
    $env:DOCKER_CONTEXT = $previousContext
    $env:KIND_EXPERIMENTAL_PROVIDER = $previousProvider
}
