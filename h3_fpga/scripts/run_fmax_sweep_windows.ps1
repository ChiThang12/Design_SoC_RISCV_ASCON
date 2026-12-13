param(
    [int]$Jobs = 12,
    [int]$CpuIcg = 1,
    [string]$RunPrefix = (Get-Date -Format 'yyyyMMdd_HHmmss')
)

$ErrorActionPreference = 'Stop'
$root = 'D:\PRJ_SoC\fpga_soc_v2'
$builder = Join-Path $root 'h3_fpga\scripts\build_pynq_z2_windows.bat'
$targets = @('bringup_20', 'bringup_625', 'bringup_75', 'perf_100', 'perf_125', 'perf_150', 'perf_166', 'perf_200')
$summary = @()

foreach ($target in $targets) {
    $runId = "fmax_$RunPrefix`_$target"
    Write-Host "[H3] === $target ($runId) ==="
    & $builder $target $Jobs $CpuIcg $runId
    $code = $LASTEXITCODE
    $report = Join-Path $root "h3_fpga\reports\$runId\timing_impl.rpt"
    $wns = 'n/a'
    if (Test-Path $report) {
        $match = Select-String -Path $report -Pattern '^\s*(-?\d+\.\d+)\s+' | Select-Object -First 1
        if ($match) { $wns = $match.Matches[0].Groups[1].Value }
    }
    $summary += [pscustomobject]@{ Target = $target; ExitCode = $code; WNS_ns = $wns; RunId = $runId }
}

$summary | Tee-Object -Variable result | Format-Table -AutoSize
$summary | Export-Csv -NoTypeInformation (Join-Path $root "h3_fpga\reports\fmax_$RunPrefix`_summary.csv")
if (($summary | Where-Object { $_.ExitCode -ne 0 }).Count -ne 0) { exit 1 }
