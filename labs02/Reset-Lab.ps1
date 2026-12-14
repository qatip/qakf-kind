# QAKF - Reset Lab 2 to its starting state
# Copyright QA / Michael Coulling-Green
#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$reset = Join-Path $root 'environment/Reset-to-Start.ps1'
$manifest = Join-Path $root 'rs.yaml'

if ($WhatIfPreference) {
    & $reset -WhatIf
    Write-Host "Would create: $manifest"
    return
}

if ($PSCmdlet.ShouldProcess('kind-qakf and course root', 'Reset classroom and prepare Lab 2')) {
    & $reset

    @'
apiVersion: apps/v1
kind: ReplicaSet
metadata:
  name: hello
  labels:
    app: hello
spec:
  replicas: 3
  selector:
    matchLabels:
      app: hello
  template:
    metadata:
      labels:
        app: hello
    spec:
      containers:
      - name: hello-world
        image: qakf/sbe:v2
        imagePullPolicy: Never
'@ | Set-Content -LiteralPath $manifest -Encoding utf8

    Write-Host "Created: $manifest"
    Write-Host 'LAB 2 RESET COMPLETE - ready to begin Lab 2.'
}
