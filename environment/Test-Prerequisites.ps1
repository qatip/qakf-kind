param([switch]$StartDocker)
. "$PSScriptRoot/Common.ps1"
if ($PSVersionTable.PSVersion.Major -lt 7) { throw 'Use PowerShell 7 (pwsh).' }
foreach ($tool in @('docker','kind','kubectl','git','helm')) { if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "$tool is missing from PATH." } }
Invoke-Native kind @('version')
Invoke-Native kubectl @('version','--client')
Invoke-Native git @('--version')
Invoke-Native helm @('version','--short')
$ready = $false
if ($StartDocker) {
    $app = Join-Path $env:ProgramFiles 'Docker/Docker/Docker Desktop.exe'
    if (-not (Get-Process 'Docker Desktop' -ErrorAction SilentlyContinue) -and (Test-Path $app)) { Start-Process $app }
}
$deadline = (Get-Date).AddMinutes(4)
do {
    $os = & docker info --format '{{.OSType}}' 2>$null
    if ($LASTEXITCODE -eq 0) { $ready = $true; break }
    if (-not $StartDocker) { break }
    Start-Sleep 5
} while ((Get-Date) -lt $deadline)
if (-not $ready) { throw 'Docker engine not ready. Start Docker Desktop and complete any first-run prompts.' }
if ($os -ne 'linux') { throw 'Switch Docker Desktop to Linux containers.' }
Invoke-Native docker @('info','--format','CPUs={{.NCPU}} MemoryBytes={{.MemTotal}}')
Write-Host 'Prerequisite checks passed. Confirm versions and capacity against SETUP.md.'
