# QAKF - Reset Lab 3 to its starting state
# Copyright QA / Michael Coulling-Green
#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$reset = Join-Path $root 'environment/Reset-to-Start.ps1'
$manifest = Join-Path $root 'lab2frontend.yaml'

if ($WhatIfPreference) {
    & $reset -WhatIf
    Write-Host 'Would create namespaces: development, production'
    Write-Host "Would create: $manifest"
    return
}

if ($PSCmdlet.ShouldProcess('kind-qakf and course root', 'Reset classroom and prepare Lab 3')) {
    & $reset -Confirm:$false

    foreach ($namespace in @('development', 'production')) {
        & kubectl --context kind-qakf create namespace $namespace
        if ($LASTEXITCODE -ne 0) { throw "Failed to create namespace $namespace." }
    }

    @'
apiVersion: apps/v1
kind: Deployment
metadata:
  labels:
    app: lab2frontend
  name: lab2frontend
spec:
  replicas: 1
  selector:
    matchLabels:
      app: lab2frontend
  template:
    metadata:
      labels:
        app: lab2frontend
    spec:
      containers:
      - image: qakf/sfe:v1
        imagePullPolicy: Never
        name: sfe
        env:
        - name: NAMESPACE
          valueFrom:
            fieldRef:
              fieldPath: metadata.namespace
'@ | Set-Content -LiteralPath $manifest -Encoding utf8

    Write-Host "Created: $manifest"
    Write-Host 'LAB 3 RESET COMPLETE - ready to begin Lab 3.'
}
