param([switch]$Recreate,[switch]$Force)
. "$PSScriptRoot/Common.ps1"
$env:KIND_EXPERIMENTAL_PROVIDER = 'docker'
if (-not $Force -and (Read-Host 'Delete ONLY the qakf KIND cluster and all its data? Type qakf') -ne 'qakf') { return }
Invoke-Native kind @('delete','cluster','--name','qakf')
if ($Recreate) { & "$PSScriptRoot/Initialize-QAKF.ps1" }
