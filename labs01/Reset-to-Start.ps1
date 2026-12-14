# QAKF - Restore classroom baseline without recreating the cluster
# Copyright QA / Michael Coulling-Green
#Requires -Version 7.0
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$context = 'kind-qakf'
$baseline = @('default','kube-node-lease','kube-public','kube-system',
              'local-path-storage','qakf-tools','traefik')

function Invoke-Kubectl {
    param([string[]]$Arguments)
    # Capture native stderr separately, preserving stdout for JSON parsing.
    $stderrFile = [System.IO.Path]::GetTempFileName()
    try {
        $output = @(& kubectl --context $context @Arguments 2> $stderrFile)
        $exitCode = $LASTEXITCODE
        foreach ($line in Get-Content -LiteralPath $stderrFile) {
            if ($line -notmatch 'v1 Endpoints is deprecated in v1\.33\+; use discovery\.k8s\.io/v1 EndpointSlice') {
                [Console]::Error.WriteLine($line)
            }
        }
        if ($exitCode -ne 0) { throw "kubectl failed: $($Arguments -join ' ') (exit $exitCode)" }
        $output
    } finally {
        Remove-Item -LiteralPath $stderrFile -Force -WhatIf:$false
    }
}
function Get-Objects {
    param([string[]]$Arguments)
    $json = Invoke-Kubectl -Arguments ($Arguments + @('-o','json')) | Out-String | ConvertFrom-Json
    return $json.items
}
function Test-BaselineObject {
    param($Item)
    $name = $Item.metadata.name
    switch ($Item.kind) {
        'Service'        { return $name -eq 'kubernetes' }
        'Endpoints'      { return $name -eq 'kubernetes' }
        'EndpointSlice'  { return $Item.metadata.labels.'kubernetes.io/service-name' -eq 'kubernetes' }
        'ServiceAccount' { return $name -eq 'default' }
        'ConfigMap'      { return $name -eq 'kube-root-ca.crt' }
        default          { return $false }
    }
}

$current = & kubectl config current-context
if ($LASTEXITCODE -ne 0 -or $current -ne $context) { throw 'Expected current context kind-qakf. No reset performed.' }
$nodes = @(Get-Objects -Arguments @('get','nodes'))
$expectedNodes = @('qakf-control-plane','qakf-worker','qakf-worker2')
if (@(Compare-Object $expectedNodes @($nodes.metadata.name)).Count -ne 0) { throw 'Unexpected QAKF node topology.' }
Invoke-Kubectl -Arguments @('wait','--for=condition=Ready','node','--all','--timeout=120s')
$namespaces = @(Get-Objects -Arguments @('get','namespaces'))
foreach ($ns in $baseline) {
    if ($ns -notin $namespaces.metadata.name) { throw "Missing baseline namespace: $ns. Platform recovery required." }
}
$extraNamespaces = @($namespaces | Where-Object { $_.metadata.name -notin $baseline })

# Discover deletable namespaced resource types; do not rely on kubectl get all.
$types = @(Invoke-Kubectl -Arguments @('api-resources','--namespaced=true','--verbs=list,delete','-o','name') |
    Where-Object { $_ -and $_ -notmatch '^(events($|\.)|bindings($|\.))' })
$targets = @(foreach ($type in $types) {
    foreach ($item in @(Get-Objects -Arguments @('get',$type,'-n','default'))) {
        if ($null -ne $item -and -not (Test-BaselineObject $item)) {
            [pscustomobject]@{ Type = $type; Name = $item.metadata.name }
        }
    }
})
# Delete controllers first so they do not recreate their dependent Pods.
$targets = @($targets | Sort-Object @{Expression={ if ($_.Type -match '^(deployments|statefulsets|daemonsets|cronjobs|jobs|replicasets|replicationcontrollers)(\.|$)') {0} else {1} }})

$gitRoot = & git -C $root rev-parse --show-toplevel
if ($LASTEXITCODE -ne 0 -or [IO.Path]::GetFullPath($gitRoot) -ne [IO.Path]::GetFullPath($root)) { throw 'Expected QAKF repository root.' }
$tracked = @(& git -C $root -c core.quotePath=false ls-files)
if ($LASTEXITCODE -ne 0) { throw 'Unable to identify tracked course files.' }
$workingFiles = @(Get-ChildItem -LiteralPath $root -File | Where-Object { $_.Name -notin $tracked -and -not $_.Name.StartsWith('.') })

Write-Warning 'Reset discards student workloads and untracked, non-hidden root files. No backup is made.'
foreach ($ns in $extraNamespaces) { Write-Host "Remove namespace: $($ns.metadata.name)" }
foreach ($item in $targets) { Write-Host "Remove default/$($item.Type)/$($item.Name)" }
foreach ($file in $workingFiles) { Write-Host "Remove working file: $($file.FullName)" }
if (-not $PSCmdlet.ShouldProcess($context,'Reset classroom workloads and working files')) { return }

foreach ($ns in $extraNamespaces) {
    Invoke-Kubectl -Arguments @('delete','namespace',$ns.metadata.name,'--ignore-not-found=true','--wait=true','--timeout=180s')
}
foreach ($item in $targets) {
    Invoke-Kubectl -Arguments @('delete',$item.Type,$item.Name,'-n','default','--ignore-not-found=true','--cascade=foreground','--wait=true','--timeout=120s')
}
# Check for remaining resources, including objects created during cleanup.
foreach ($type in $types) {
    $remaining = @(Get-Objects -Arguments @('get',$type,'-n','default') | Where-Object { $null -ne $_ -and -not (Test-BaselineObject $_) })
    if ($remaining.Count) { throw "Unexpected remaining resources of type $type in default. Rerun reset or contact instructor." }
}
$actual = @((Get-Objects -Arguments @('get','namespaces')).metadata.name)
if (@(Compare-Object $baseline $actual).Count -ne 0) { throw 'Unexpected namespace state after reset.' }
& kubectl config set-context $context --namespace=default
if ($LASTEXITCODE -ne 0) { throw 'Unable to reset working namespace.' }
Invoke-Kubectl -Arguments @('rollout','status','deployment/coredns','-n','kube-system','--timeout=120s')
Invoke-Kubectl -Arguments @('rollout','status','deployment/metrics-server','-n','kube-system','--timeout=120s')
Invoke-Kubectl -Arguments @('rollout','status','deployment/traefik','-n','traefik','--timeout=120s')
Invoke-Kubectl -Arguments @('wait','--for=condition=Ready','pod/http-probe','-n','qakf-tools','--timeout=120s')
foreach ($file in $workingFiles) { Remove-Item -LiteralPath $file.FullName -ErrorAction Stop }
Write-Host 'QAKF RESET COMPLETE - ready for class start.' -ForegroundColor Green
