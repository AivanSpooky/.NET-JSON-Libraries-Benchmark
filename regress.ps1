param (
    [string]$mode = "test"  # "test" → 1 trial, "full" → 100 trials
)

$trials = if ($mode -eq "full") { 10 } else { 1 }
$hostAppPort = 8081
$projectName = (Split-Path -Path (Get-Location).Path -Leaf).ToLower()
$networkName = "${projectName}_monitoring"

# ---------- Папки ----------
New-Item -ItemType Directory -Force -Path results/regress | Out-Null
docker exec k6 mkdir -p /scripts/results/regress

# ---------- Параметры ----------
$timeout_seconds = 15
$recovery_rps = 10
$stable_duration_ms = 500
$recovery_duration = "1m"  # ← теперь используется
$stable_sequence = 5  # Сколько стабильных запросов подряд для подтверждения

$frameworks = @("newtonsoft", "systemtext")
$modes = @("ser", "deser")
$json_types = @("flat", "nested", "mixed")

# ---------- Один CSV на каждый тип ----------
function Get-CsvPath {
    param($fw, $m, $jt, $phase)  # phase = "" или "-recovery"
    return "results/regress/${fw}-${m}-${jt}${phase}.csv"
}

# ---------- Запуск Python‑скрипта ----------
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

            # ---------- Один файл‑результат на комбинацию ----------
            $resultCsv = Get-CsvPath $fw $m $jt ""
            $recoveryCsv = Get-CsvPath $fw $m $jt "-recovery"

            for ($i = 1; $i -le $trials; $i++) {
                Write-Host "`n=== Trial $i : $fw-$m-$jt ===" -ForegroundColor Cyan

                $containerName = "regress-$fw-$m-$jt-$i"
                docker run -d --network $networkName -p ${hostAppPort}:8080 --name $containerName --cpus=1 --memory=512m $image | Out-Null
                Start-Sleep -Seconds 12  # время на старт приложения

                $startUnix = [math]::Round((Get-Date).ToUniversalTime().Subtract((New-Object DateTime 1970,1,1)).TotalSeconds)

                # ---------- BREAK ----------
                $breakScript = "/scripts/regress/break_${jt}_${m}.js"
                $tempBreakContainer = "/scripts/results/regress/temp_break.csv"
                $hostTempBreak = "results/regress/temp_break.csv"
                Invoke-K6 $breakScript $tempBreakContainer @{
                    APP_PORT = $hostAppPort
                    TIMEOUT_SECONDS = $timeout_seconds
                }
                docker cp "k6:$tempBreakContainer" $hostTempBreak | Out-Null

                # Append to resultCsv without header if not first
                if (Test-Path $resultCsv) {
                    Get-Content $hostTempBreak | Select-Object -Skip 1 | Add-Content $resultCsv
                } else {
                    Copy-Item $hostTempBreak $resultCsv
                }

                # ---------- Извлекаем Break‑point из temp (this trial only) ----------
                $df = Import-Csv $hostTempBreak | Where-Object metric_name -in 'http_reqs','vus','http_req_duration'
                $breakRow = $df | Where-Object { $_.metric_name -eq 'http_req_duration' -and [double]$_.metric_value -gt 1000 } | Select-Object -First 1
                $breakRPS = if ($breakRow) {
                    ($df | Where-Object timestamp -eq $breakRow.timestamp | Where-Object metric_name -eq 'http_reqs').metric_value
                } else { "N/A" }
                $breakVU = if ($breakRow) {
                    ($df | Where-Object timestamp -eq $breakRow.timestamp | Where-Object metric_name -eq 'vus').metric_value
                } else { "N/A" }

                $startRecovery = [math]::Round((Get-Date).ToUniversalTime().Subtract((New-Object DateTime 1970,1,1)).TotalSeconds)

                # ---------- RECOVERY ----------
                $recScript = "/scripts/regress/recovery_${jt}_${m}.js"
                $tempRecoveryContainer = "/scripts/results/regress/temp_recovery.csv"
                $hostTempRecovery = "results/regress/temp_recovery.csv"
                Invoke-K6 $recScript $tempRecoveryContainer @{
                    APP_PORT = $hostAppPort
                    RECOVERY_RPS = $recovery_rps
                    STABLE_MS = $stable_duration_ms
                    RECOVERY_DURATION = $recovery_duration  # ← Добавлено
                }
                docker cp "k6:$tempRecoveryContainer" $hostTempRecovery | Out-Null

                # Append to recoveryCsv without header if not first
                if (Test-Path $recoveryCsv) {
                    Get-Content $hostTempRecovery | Select-Object -Skip 1 | Add-Content $recoveryCsv
                } else {
                    Copy-Item $hostTempRecovery $recoveryCsv
                }

                # ---------- Recovery time из temp (this trial only) ----------
                $recData = Import-Csv $hostTempRecovery | Where-Object metric_name -eq 'http_req_duration' | Sort-Object timestamp
                $stableRows = $recData | Where-Object { [double]$_.metric_value -lt $stable_duration_ms }
                $recoverySec = if ($stableRows.Count -ge $stable_sequence) {
                    [double]($stableRows[$stable_sequence - 1].timestamp) - $startRecovery  # Время последнего в последовательности
                } else { "Not stabilized" }

                # ---------- Записываем в один общий CSV ----------
                $line = [PSCustomObject]@{
                    Framework = $fw
                    Mode = $m
                    JsonType = $jt
                    Trial = $i
                    BreakRPS = $breakRPS
                    BreakVU = $breakVU
                    RecoveryTimeSec = $recoverySec
                }
                $line | Export-Csv "results/regress/REGRESSION_SUMMARY.csv" -NoTypeInformation -Append -Encoding UTF8

                Write-Host "Break RPS = $breakRPS  |  VU = $breakVU  |  Recovery = $recoverySec s" -ForegroundColor Green

                # Cleanup temp in container and host
                docker exec k6 rm $tempBreakContainer $tempRecoveryContainer 2>$null
                Remove-Item $hostTempBreak, $hostTempRecovery -Force -ErrorAction SilentlyContinue

                docker stop $containerName | Out-Null
                docker rm $containerName | Out-Null
                Start-Sleep -Seconds 5
            }
        }
    }
}