# param (
#     [string]$mode = "test"  # "test" for 1 trial each, "full" for 100 trials each
# )

# # Determine trials based on mode
# $trials = If ($mode -eq "full") { 100 } Else { 1 }

# $hostAppPort = 8081

# # Project/network name
# $projectName = (Split-Path -Path (Get-Location).Path -Leaf).ToLower()
# $networkName = "${projectName}_monitoring"

# New-Item -ItemType Directory -Force -Path results

# # Frameworks and modes
# $frameworks = @("newtonsoft", "systemtext")
# $modes = @("ser", "deser")

# foreach ($framework in $frameworks) {
#     $image = If ($framework -eq "systemtext") { "json-systemtext:latest" } Else { "json-newtonsoft:latest" }

#     foreach ($m in $modes) {
#         for ($i = 1; $i -le $trials; $i++) {
#             Write-Host "Trial $i for $framework-$m"
#             $containerName = "bench-$framework-$m-$i"

#             Write-Host "App Port: $hostAppPort, Network: $networkName"
#             $dockerCommand = "docker run -d --network $networkName -p ${hostAppPort}:8080 --name $containerName $image"
#             Write-Host "Executing: $dockerCommand"

#             Invoke-Expression $dockerCommand
#             Start-Sleep -Seconds 10

#             docker ps | Select-String $containerName

#             $startTime = [math]::Round((Get-Date).ToUniversalTime().Subtract((New-Object datetime 1970,1,1)).TotalSeconds)

#             # Run mode-specific k6
#             $k6_suffix = If ($m -eq "ser") { "_ser.js" } Else { "_deser.js" }
#             docker exec k6 env APP_PORT=$hostAppPort k6 run /scripts/nested$k6_suffix --out csv=/scripts/results/$framework-$m-nested.csv
#             docker exec k6 env APP_PORT=$hostAppPort k6 run /scripts/flat$k6_suffix --out csv=/scripts/results/$framework-$m-flat.csv
#             docker exec k6 env APP_PORT=$hostAppPort k6 run /scripts/mixed$k6_suffix --out csv=/scripts/results/$framework-$m-mixed.csv

#             Start-Sleep -Seconds 50

#             $endTime = [math]::Round((Get-Date).ToUniversalTime().Subtract((New-Object datetime 1970,1,1)).TotalSeconds)

#             # Export to single file per metric (append mode in export.py)
#             $metric_prefix = If ($m -eq "ser") { "json_serialization_duration_seconds" } Else { "json_deserialization_duration_seconds" }
#             python export.py "rate(${metric_prefix}_sum[5m]) / rate(${metric_prefix}_count[5m])" "results/$framework-$m-dur.csv" $startTime $endTime
#             python export.py "rate(container_cpu_usage_seconds_total{name='$containerName'}[5m]) * 100" "results/$framework-$m-cpu.csv" $startTime $endTime
#             python export.py "container_memory_usage_bytes{name='$containerName'} / 1024 / 1024" "results/$framework-$m-ram.csv" $startTime $endTime
#             python export.py "rate(dotnet_gc_pause_seconds_sum{job='dotnet-app'}[5m])" "results/$framework-$m-gc.csv" $startTime $endTime
#             python export.py "rate(dotnet_gc_allocated_bytes_total{job='dotnet-app'}[5m]) / 1024 / 1024" "results/$framework-$m-gc_ram.csv" $startTime $endTime  # Fixed here
#             python export.py "dotnet_gc_cpu_ratio{job='dotnet-app'} * 100" "results/$framework-$m-gc_cpu.csv" $startTime $endTime

#             docker stop $containerName
#             docker rm $containerName

#             Start-Sleep -Seconds 10
#         }
#     }
# }

# Write-Host "Trials complete. Analyze in jupyter/analysis.ipynb"
param (
    [string]$mode = "test"  # "test" for 1 trial each, "full" for 100 trials each
)

# Determine trials based on mode
$trials = If ($mode -eq "full") { 100 } Else { 1 }

$hostAppPort = 8081

# Project/network name
$projectName = (Split-Path -Path (Get-Location).Path -Leaf).ToLower()
$networkName = "${projectName}_monitoring"

New-Item -ItemType Directory -Force -Path results

# Frameworks and modes
$frameworks = @("newtonsoft", "systemtext")
$modes = @("ser", "deser")

foreach ($framework in $frameworks) {
    $image = If ($framework -eq "systemtext") { "json-systemtext:latest" } Else { "json-newtonsoft:latest" }

    foreach ($m in $modes) {
        for ($i = 1; $i -le $trials; $i++) {
            Write-Host "Trial $i for $framework-$m"
            $containerName = "bench-$framework-$m-$i"

            Write-Host "App Port: $hostAppPort, Network: $networkName"
            $dockerCommand = "docker run -d --network $networkName -p ${hostAppPort}:8080 --name $containerName --cpus=1 --memory=512m $image"
            Write-Host "Executing: $dockerCommand"

            Invoke-Expression $dockerCommand
            Start-Sleep -Seconds 10

            docker ps | Select-String $containerName

            $startTime = [math]::Round((Get-Date).ToUniversalTime().Subtract((New-Object datetime 1970,1,1)).TotalSeconds)

            # Run mode-specific k6
            $k6_suffix = If ($m -eq "ser") { "_ser.js" } Else { "_deser.js" }
            docker exec k6 env APP_PORT=$hostAppPort k6 run /scripts/nested$k6_suffix --out csv=/scripts/results/$framework-$m-nested.csv
            docker exec k6 env APP_PORT=$hostAppPort k6 run /scripts/flat$k6_suffix --out csv=/scripts/results/$framework-$m-flat.csv
            docker exec k6 env APP_PORT=$hostAppPort k6 run /scripts/mixed$k6_suffix --out csv=/scripts/results/$framework-$m-mixed.csv

            Start-Sleep -Seconds 50

            $endTime = [math]::Round((Get-Date).ToUniversalTime().Subtract((New-Object datetime 1970,1,1)).TotalSeconds)

            # Export to single file per metric (append mode in export.py)
            $metric_prefix = If ($m -eq "ser") { "json_serialization_duration_seconds" } Else { "json_deserialization_duration_seconds" }
            python export.py "rate(${metric_prefix}_sum[5m]) / rate(${metric_prefix}_count[5m])" "results/$framework-$m-dur.csv" $startTime $endTime
            python export.py "rate(container_cpu_usage_seconds_total{name='$containerName'}[5m]) * 100" "results/$framework-$m-cpu.csv" $startTime $endTime
            python export.py "container_memory_usage_bytes{name='$containerName'} / 1024 / 1024" "results/$framework-$m-ram.csv" $startTime $endTime
            python export.py "rate(dotnet_gc_pause_seconds_sum{job='dotnet-app'}[5m])" "results/$framework-$m-gc.csv" $startTime $endTime
            python export.py "rate(dotnet_gc_allocated_bytes_total{job='dotnet-app'}[5m]) / 1024 / 1024" "results/$framework-$m-gc_ram.csv" $startTime $endTime  # Fixed here
            python export.py "dotnet_gc_cpu_ratio{job='dotnet-app'} * 100" "results/$framework-$m-gc_cpu.csv" $startTime $endTime

            docker stop $containerName
            docker rm $containerName

            Start-Sleep -Seconds 10
        }
    }
}

Write-Host "Trials complete. Analyze in jupyter/analysis.ipynb"