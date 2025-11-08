import subprocess
import os
import sys
import time

def run_k6(container, script, csv_path, env=None):
    cmd = ["docker", "exec"]
    if env:
        for k, v in env.items():
            cmd += ["-e", f"{k}={v}"]
    cmd += [container, "k6", "run", script, "--out", f"csv={csv_path}"]
    print("RUN ►", " ".join(cmd))
    result = subprocess.run(cmd, capture_output=True, text=True)
    print(result.stdout)
    if result.returncode != 0:
        print("ERROR ►", result.stderr)
        return False
    time.sleep(3)
    return True

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python export_regress.py <script> <csv_container_path> [KEY=VAL ...]")
        sys.exit(1)
    script = sys.argv[1]
    csv_path = sys.argv[2]
    env = {}
    for a in sys.argv[3:]:
        if "=" in a:
            k, v = a.split("=", 1)
            env[k] = v
    if run_k6("k6", script, csv_path, env):
        print("Run complete")