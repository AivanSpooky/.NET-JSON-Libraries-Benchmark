param (
    [string]$mode = "test",  # "test" → 1 trial, "full" → 10 trials
    [int]$peak_vus = 500  # Max VUs for peak load, adjust as needed
)

$trials = if ($mode -eq "full") { 15 } else { 1 }
$hostAppPort = 8081
$projectName = (Split-Path -Path (Get-Location).Path -Leaf).ToLower()
$networkName = "${projectName}_monitoring"

# Папки для peakload
New-Item -ItemType Directory -Force -Path results/peakload | Out-Null
docker exec k6 mkdir -p /scripts/results/peakload

# Параметры
$peak_duration = "1m"  # Короткий этап для скорости
$frameworks = @("systemtext", "newtonsoft")
$modes = @("ser", "deser")
$json_types = @("flat", "nested", "mixed")

# Запуск Python-скрипта k6
function Invoke-K6 {
    param($script, $csvContainerPath, $env)
    $envArgs = $env.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }
    $args = @("export_regress.py", $script, $csvContainerPath) + $envArgs
    python @args
}

foreach ($fw in $frameworks) {
    $image = if ($fw -eq "systemtext") { "json-systemtext:latest" } else { "json-newtonsoft:latest" }

    foreach ($m in $modes) {
        foreach ($jt in $json_types) {
            $resultCsv = "results/peakload/${fw}-${m}-${jt}.csv"

            for ($i = 1; $i -le $trials; $i++) {
                Write-Host "`n=== PeakLoad Trial $i : $fw-$m-$jt (VUs: $peak_vus) ===" -ForegroundColor Cyan

                $containerName = "peakload-$fw-$m-$jt-$i"
                docker run -d --network $networkName -p ${hostAppPort}:8080 --name $containerName --cpus=1 --memory=512m $image | Out-Null
                Start-Sleep -Seconds 12

                $startUnix = [math]::Round((Get-Date).ToUniversalTime().Subtract((New-Object DateTime 1970,1,1)).TotalSeconds)

                # Peak load k6 (constant VUs at peak level)
                $peakScript = "/scripts/regress/recovery_${jt}_${m}.js"  # Reuse, but with constant VUs
                $tempContainer = "/scripts/results/peakload/temp_peak.csv"
                $hostTemp = "results/peakload/temp_peak.csv"
                Invoke-K6 $peakScript $tempContainer @{
                    APP_PORT = $hostAppPort
                    PEAK_VUS = $peak_vus
                    PEAK_DURATION = $peak_duration
                    STABLE_MS = 500
                }
                docker cp "k6:$tempContainer" $hostTemp | Out-Null

                # Append to resultCsv
                if (Test-Path $resultCsv) {
                    Get-Content $hostTemp | Select-Object -Skip 1 | Add-Content $resultCsv
                } else {
                    Copy-Item $hostTemp $resultCsv
                }

                # Quick RPS calc for console (from temp CSV)
                $tempDf = Import-Csv $hostTemp | Where-Object metric_name -eq 'http_reqs'
                if ($tempDf) {
                    $totalReqs = ($tempDf.metric_value | Measure-Object -Sum).Sum
                    $totalDur = ($tempDf.timestamp | Measure-Object -Maximum -Minimum).Maximum - ($tempDf.timestamp | Measure-Object -Maximum -Minimum).Minimum
                    $avgRps = if ($totalDur -gt 0) { $totalReqs / $totalDur } else { 0 }
                    Write-Host "Avg RPS this trial: $avgRps (VUs * reqs/sec)" -ForegroundColor Green
                }

                $endUnix = [math]::Round((Get-Date).ToUniversalTime().Subtract((New-Object DateTime 1970,1,1)).TotalSeconds)

                # Export metrics (same as benchmark)
                $metric_prefix = If ($m -eq "ser") { "json_serialization_duration_seconds" } Else { "json_deserialization_duration_seconds" }
                python export.py "rate(${metric_prefix}_sum[5m]) / rate(${metric_prefix}_count[5m])" "results/peakload/$fw-$m-dur.csv" $startUnix $endUnix
                python export.py "rate(container_cpu_usage_seconds_total{name='$containerName'}[5m]) * 100" "results/peakload/$fw-$m-cpu.csv" $startUnix $endUnix
                python export.py "container_memory_usage_bytes{name='$containerName'} / 1024 / 1024" "results/peakload/$fw-$m-ram.csv" $startUnix $endUnix
                python export.py "rate(dotnet_gc_pause_seconds_sum{job='dotnet-app'}[5m])" "results/peakload/$fw-$m-gc.csv" $startUnix $endUnix
                python export.py "rate(dotnet_gc_allocated_bytes_total{job='dotnet-app'}[5m]) / 1024 / 1024" "results/peakload/$fw-$m-gc_ram.csv" $startUnix $endUnix
                python export.py "dotnet_gc_cpu_ratio{job='dotnet-app'} * 100" "results/peakload/$fw-$m-gc_cpu.csv" $startUnix $endUnix

                # Cleanup
                docker exec k6 rm $tempContainer 2>$null
                Remove-Item $hostTemp -Force -ErrorAction SilentlyContinue
                docker stop $containerName | Out-Null
                docker rm $containerName | Out-Null
                Start-Sleep -Seconds 5
            }
        }
    }
}