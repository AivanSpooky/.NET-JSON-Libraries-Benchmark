import requests
import csv
import time
import sys
import os

def export_query(query, filename, start=None, end=None):
    if not start:
        start = int(time.time()) - 7200
    if not end:
        end = int(time.time())
    params = {'query': query, 'start': start, 'end': end, 'step': '15s'}
    response = requests.get('http://localhost:9090/api/v1/query_range', params=params)
    print(f"Query: {query} - Status: {response.status_code} - Content: {response.text[:200]}")
    results = response.json().get('data', {}).get('result', [])

    mode = 'a' if os.path.exists(filename) else 'w'  # Append if exists
    with open(filename, mode, newline='') as f:
        writer = csv.writer(f)
        if mode == 'w':
            writer.writerow(['timestamp', 'value'])  # Headers only on new
        for result in results:
            for value in result.get('values', []):
                writer.writerow(value)
    if not results:
        print(f"No data for query: {query}")

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python export.py <query> <filename> [start] [end]")
        sys.exit(1)
    query = sys.argv[1]
    filename = sys.argv[2]
    start = float(sys.argv[3]) if len(sys.argv) > 3 else None
    end = float(sys.argv[4]) if len(sys.argv) > 4 else None
    export_query(query, filename, start, end)