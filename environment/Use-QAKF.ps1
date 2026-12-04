. "$PSScriptRoot/Common.ps1"
Assert-Qakf
Invoke-Native kubectl @('config','set-context','kind-qakf','--namespace=default')
function Invoke-QakfHttp {
    param([Parameter(Mandatory)][string]$Url,[string]$Data,[int]$Timeout=10)
    $a = @('--context','kind-qakf','-n','qakf-tools','exec','http-probe','--','curl','-fsS','--max-time',"$Timeout")
    if ($PSBoundParameters.ContainsKey('Data')) { $a += @('-d',$Data) }
    & kubectl @a $Url
}
Write-Host 'QAKF HTTP helper loaded. Run kubectl config current-context before each lab.'
