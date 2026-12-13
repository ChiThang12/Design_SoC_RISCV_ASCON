<#
Run the direct ASCON gateway request from native Windows PowerShell.

Usage:
  .\run_gateway_client.ps1
  .\run_gateway_client.ps1 -Port COM6 -Stream 0 -Timeout 10

Close PuTTY/Tera Term first: only one application may own the COM port.
#>
[CmdletBinding()]
param(
    [ValidatePattern('^COM\d+$')]
    [string]$Port = 'COM6',

    [ValidateRange(0, 1)]
    [int]$Stream = 0,

    [ValidateRange(1, 60)]
    [int]$Timeout = 10
)

$ErrorActionPreference = 'Stop'
$client = Join-Path $PSScriptRoot 'gateway_client.py'

if (-not (Test-Path -LiteralPath $client)) {
    throw "gateway_client.py not found beside this script: $client"
}

try {
    & py -3 -c "import serial" 2>$null
    if ($LASTEXITCODE -ne 0) { throw 'py -3 cannot import pyserial' }
} catch {
    throw 'Python 3 + pyserial is required. Install it with: py -3 -m pip install pyserial'
}

Write-Host "[H3] Sending direct ASCON request on $Port (stream $Stream)"
& py -3 $client --port $Port --stream $Stream --timeout $Timeout
exit $LASTEXITCODE
