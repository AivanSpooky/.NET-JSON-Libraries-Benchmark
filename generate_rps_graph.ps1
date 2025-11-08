param (
    [string]$fw = "systemtext",  # Framework: systemtext or newtonsoft
    [string]$mode = "ser",       # Mode: ser or deser
    [string]$json_type = "flat"  # JsonType: flat, nested, mixed
)

# Paths
$regress_dir = "results/regress/"
$csv_break = "${regress_dir}${fw}-${mode}-${json_type}.csv"

# Check if file exists
if (-not (Test-Path $csv_break)) {
    Write-Host "CSV file not found: $csv_break" -ForegroundColor Red
    exit
}

# Python code for analysis and graphing (embedded in script)
$pythonCode = @"
import pandas as pd
import matplotlib.pyplot as plt
import numpy as np
import sys

# Arguments from PS1
fw = sys.argv[1]
mode = sys.argv[2]
json_type = sys.argv[3]
csv_break = sys.argv[4]

# Load data
df = pd.read_csv(csv_break)
df['timestamp'] = pd.to_datetime(df['timestamp'], unit='s')
df = df.sort_values('timestamp')

# Segments (if multiple trials)
threshold = 30  # sec, for segment separation
diffs = df['timestamp'].diff().dt.total_seconds() > threshold
df['segment'] = diffs.cumsum()
df['relative_time'] = (df['timestamp'] - df.groupby('segment')['timestamp'].transform('min')).dt.total_seconds()

# For each segment: break point and RPS
for seg, group in df.groupby('segment'):
    # RPS data
    rps_group = group[group['metric_name'] == 'http_reqs'].copy()
    rps_group['time_bin'] = rps_group['relative_time'].round()
    rps = rps_group.groupby('time_bin')['metric_value'].sum()

    # Break point (duration >1000 or failed >0)
    mask = ((group['metric_name'] == 'http_req_duration') & (group['metric_value'] > 1000)) | \
           ((group['metric_name'] == 'http_req_failed') & (group['metric_value'] > 0))
    bp_time = group[mask]['relative_time'].min()

    if pd.notna(bp_time):
        bp_bin = round(bp_time)
        print(f"Break point at ~{bp_time:.2f}s (RPS max: {rps.max() if not rps.empty else 'N/A'})")

        # RPS Graph
        plt.figure(figsize=(10, 6))
        plt.plot(rps.index, rps.values, label='RPS', color='blue')
        plt.axvline(x=bp_bin, color='red', linestyle='--', label='Break Point')
        plt.title(f'RPS Over Time ({fw}-{mode}-{json_type}, Segment {seg})')
        plt.xlabel('Relative Time (s)')
        plt.ylabel('RPS')
        plt.legend()
        plt.grid(True)
        plt.savefig(f"{csv_break.replace('.csv', '')}_rps_graph_seg{seg}.png")
        plt.close()  # Close to avoid display in non-interactive mode
"@

# Save Python code to temporary file
$pyFile = "temp_rps_graph.py"
$pythonCode | Out-File -FilePath $pyFile -Encoding utf8

# Run Python
python $pyFile $fw $mode $json_type $csv_break

# Delete temporary file
Remove-Item $pyFile

Write-Host "Graph saved in: ${csv_break.replace('.csv', '')}_rps_graph_*.png" -ForegroundColor Green