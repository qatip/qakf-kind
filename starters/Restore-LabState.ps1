param([Parameter(Mandatory)][ValidateSet('3','4','5','6','AllDone')][string]$Lab,[switch]$ReplaceNamespaces)
. "$PSScriptRoot/../environment/Common.ps1"
Assert-Qakf
function K { Invoke-Native kubectl (@('--context','kind-qakf') + $args) }
if ($ReplaceNamespaces) {
    K delete namespace production development --ignore-not-found --wait=true
}
foreach ($ns in @('production','development')) {
    $exists = & kubectl --context kind-qakf get namespace $ns --ignore-not-found -o name
    if ($LASTEXITCODE -ne 0) { throw 'Namespace check failed' }
    if (-not $exists) { K create namespace $ns }
    if ($Lab -eq '3') { continue }
    $colour = if ($ns -eq 'production') {'green'} else {'purple'}
    $password = if ($ns -eq 'production') {'ReallySecret'} else {'MySecretPhrase'}
    kubectl --context kind-qakf -n $ns create configmap settings --from-literal="colour=$colour" --dry-run=client -o yaml | kubectl --context kind-qakf apply -f -
    if ($LASTEXITCODE -ne 0) { throw 'ConfigMap restore failed' }
    kubectl --context kind-qakf -n $ns create secret generic secrets --from-literal="password=$password" --dry-run=client -o yaml | kubectl --context kind-qakf apply -f -
    if ($LASTEXITCODE -ne 0) { throw 'Secret restore failed' }
    if ($Lab -eq '4') { continue }
    $version = if ($ns -eq 'production') {'v1'} else {'v2'}
    $deploymentJson = & kubectl --context kind-qakf -n $ns create deployment backend --image="qakf/sbe:$version" --dry-run=client -o json
    if ($LASTEXITCODE -ne 0) { throw 'Backend manifest generation failed' }
    $deployment = $deploymentJson | ConvertFrom-Json
    $deployment.spec.template.spec.containers[0] | Add-Member -NotePropertyName imagePullPolicy -NotePropertyValue Never -Force
    $deployment | ConvertTo-Json -Depth 100 | kubectl --context kind-qakf -n $ns apply -f -
    if ($LASTEXITCODE -ne 0) { throw 'Backend restore failed' }
    K apply -n $ns -f "$PSScriptRoot/../solutions/labs04/04_01_lab4frontend.yaml"
    foreach ($app in @('frontend','backend')) {
        kubectl --context kind-qakf -n $ns expose deployment $app --port=80 --target-port=8080 --dry-run=client -o yaml | kubectl --context kind-qakf apply -f -
        if ($LASTEXITCODE -ne 0) { throw 'Service restore failed' }
        K -n $ns rollout status "deployment/$app" --timeout=180s
    }
}
if ($Lab -in @('5','6','AllDone')) {
    & "$PSScriptRoot/../environment/Install-Ingress.ps1"
    K apply -f "$PSScriptRoot/../solutions/labs04/04_03_dev_ingress.yaml"
    K apply -f "$PSScriptRoot/../solutions/labs04/04_03_prod_ingress.yaml"
}
if ($Lab -eq '6') { K delete job randoms --ignore-not-found; Write-Host 'Now create the randoms Job in Lab 6 task 1 from solutions/labs06/06_01_job.yaml.' }
if ($Lab -eq 'AllDone') { & "$PSScriptRoot/../environment/Install-Metrics.ps1" }
Write-Host 'Catch-up state ready. AllDone follows original starter intent (networking and metrics), not completion of every exercise.'
