# QAKF - Reset classroom application state
# Copyright QA / Michael Coulling-Green
# Removes the development and production namespaces from kind-qakf only.
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'
$context = 'kind-qakf'

function Invoke-Kubectl {
    param([string[]]$Arguments)
    & kubectl --context $context @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "kubectl failed (exit $LASTEXITCODE): $($Arguments -join ' ')"
    }
}

Write-Host 'Checking QAKF cluster...' -ForegroundColor Cyan
Invoke-Kubectl -Arguments @('get', 'nodes')
Invoke-Kubectl -Arguments @('wait', '--for=condition=Ready', 'node', '--all', '--timeout=120s')

foreach ($namespace in @('development', 'production')) {
    if ($PSCmdlet.ShouldProcess("$context/$namespace", 'Delete namespace and all namespaced resources')) {
        Invoke-Kubectl -Arguments @('delete', 'namespace', $namespace, '--ignore-not-found=true', '--wait=true', '--timeout=180s')
    }
}

if ($WhatIfPreference) { return }

Write-Host 'Validating retained classroom components...' -ForegroundColor Cyan
Invoke-Kubectl -Arguments @('rollout', 'status', 'deployment/coredns', '-n', 'kube-system', '--timeout=120s')
Invoke-Kubectl -Arguments @('rollout', 'status', 'deployment/metrics-server', '-n', 'kube-system', '--timeout=120s')
Invoke-Kubectl -Arguments @('rollout', 'status', 'deployment/traefik', '-n', 'traefik', '--timeout=120s')
Invoke-Kubectl -Arguments @('wait', '--for=condition=Ready', 'pod/http-probe', '-n', 'qakf-tools', '--timeout=120s')
Invoke-Kubectl -Arguments @('get', 'namespaces')
Invoke-Kubectl -Arguments @('get', 'ingress', '-A')
Write-Host 'QAKF application namespaces reset to class start.' -ForegroundColor Green
