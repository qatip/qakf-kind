$ErrorActionPreference = 'Stop'
function Invoke-Native {
    param([string]$Exe, [string[]]$Arguments)
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Exe failed ($LASTEXITCODE): $Arguments" }
}
function Assert-Qakf {
    $clusters = @(Invoke-Native kind @('get','clusters'))
    if ($clusters -notcontains 'qakf') { throw 'Create the qakf cluster first.' }
    $ctx = Invoke-Native kubectl @('config','current-context')
    if ($ctx -ne 'kind-qakf') { throw 'Wrong context. Run kubectl config use-context kind-qakf.' }
    $nodes = (Invoke-Native kubectl @('--context','kind-qakf','get','nodes','-o','json') | Out-String | ConvertFrom-Json).items
    if (@($nodes).Count -ne 3 -or @($nodes.metadata.name | Where-Object { $_ -notin @('qakf-control-plane','qakf-worker','qakf-worker2') }).Count -gt 0) { throw 'Unexpected node topology.' }
}
