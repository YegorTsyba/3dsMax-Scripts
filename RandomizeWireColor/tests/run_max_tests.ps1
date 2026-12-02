# Runs a MAXScript test file in 3ds Max without UI (3dsmaxbatch.exe) and prints the result.
# Usage:  powershell -ExecutionPolicy Bypass -File run_max_tests.ps1 YT_RandomizeWireColor_tests.ms [2027]
param(
    [Parameter(Mandatory = $true)][string]$Script,
    [string]$MaxVersion = "2027"
)
$batch = "C:\Program Files\Autodesk\3ds Max $MaxVersion\3dsmaxbatch.exe"
if (-not (Test-Path $batch)) { Write-Error "Not found: $batch"; exit 2 }
$scriptPath = (Resolve-Path $Script).Path
$env:YT_TEST_RESULT = [System.IO.Path]::ChangeExtension($scriptPath, ".result.txt")
Remove-Item $env:YT_TEST_RESULT -ErrorAction SilentlyContinue
$process = Start-Process $batch -ArgumentList "`"$scriptPath`"" -NoNewWindow -Wait -PassThru
if (Test-Path $env:YT_TEST_RESULT) { Get-Content $env:YT_TEST_RESULT } else { Write-Output "No result file - see the 3dsmaxbatch output." }
exit $process.ExitCode
