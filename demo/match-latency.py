#!/usr/bin/env python3
"""Match reactive + callback txs to the 10 latency runs by originTimestamp,
write demo/latency-runs-full.csv, print stats, and inject rows into the dashboard."""
import csv, os, re, statistics

BASE = os.path.expanduser("~/workspace/reactive-omni")
D = os.path.join(BASE, "demo")

runs = list(csv.DictReader(open(os.path.join(D, "latency-runs.csv"))))

# originTimestamp per run from the origin receipt's PriceUpdated log data
for r in runs:
    txt = open(os.path.join(D, "latency", f"run{r['run']}-origin.txt")).read()
    m = re.search(r'"blockTimestamp":"0x([0-9a-f]+)"', txt)
    r["origin_ts"] = int(m.group(1), 16) if m else None

def parse_logs(path):
    """Return list of dicts: tx, block, words (decoded uint256 params or data words)."""
    txt = open(path).read()
    out = []
    for block in txt.split("- address:")[1:]:
        tx = re.search(r"transactionHash:\s*(0x[0-9a-f]{64})", block)
        bn = re.search(r"blockNumber:\s*(\d+)", block)
        params = re.findall(r"param\d+:\s*(\d+)", block)
        data = re.search(r"data:\s*(0x[0-9a-f]+)", block)
        words = []
        if params:
            words = [int(p) for p in params]
        elif data:
            h = data.group(1)[2:]
            words = [int(h[i:i+64], 16) for i in range(0, len(h), 64)]
        out.append({"tx": tx.group(1) if tx else "", "block": bn.group(1) if bn else "", "words": words})
    return out

exec_logs = parse_logs(os.path.join(D, "latency", "executor-logs.txt"))
reac_logs = parse_logs(os.path.join(D, "latency", "reactive-logs.txt"))
print(f"executor logs: {len(exec_logs)}, reactive logs: {len(reac_logs)}")

# executor StopLossExecuted data words: [price, originTimestamp, executedAt]
# reactive StopLossTriggered params: [price, threshold, originTimestamp, reactiveTimestamp]
for r in runs:
    ts = r["origin_ts"]
    cb = next((l for l in exec_logs if len(l["words"]) >= 3 and l["words"][1] == ts), None)
    rc = next((l for l in reac_logs if len(l["words"]) >= 4 and l["words"][2] == ts), None)
    r["callback_tx"] = cb["tx"] if cb else ""
    r["callback_block"] = cb["block"] if cb else ""
    r["reactive_tx"] = rc["tx"] if rc else ""
    r["reactive_block"] = rc["block"] if rc else ""

full = os.path.join(D, "latency-runs-full.csv")
with open(full, "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=["run", "reset_tx", "origin_tx", "origin_block", "origin_ts",
                                      "reactive_tx", "reactive_block", "callback_tx", "callback_block",
                                      "latency_s", "executed_price", "execution_count"])
    w.writeheader()
    for r in runs:
        w.writerow({k: r.get(k, "") for k in w.fieldnames})

lats = [int(r["latency_s"]) for r in runs]
stats = {"median": statistics.median(lats), "min": min(lats), "max": max(lats),
         "mean": round(statistics.mean(lats), 2), "runs": lats}
print("latencies:", lats)
print("stats:", stats)
unmatched = [r["run"] for r in runs if not r["callback_tx"] or not r["reactive_tx"]]
print("unmatched runs:", unmatched or "none")

# inject into dashboard
dash_path = os.path.join(BASE, "dashboard", "index.html")
html = open(dash_path).read()
rows = ""
for r in runs:
    rows += (f'<tr><td>{r["run"]}</td>'
             f'<td class="hash"><a href="https://sepolia.basescan.org/tx/{r["origin_tx"]}" target="_blank" rel="noopener">{r["origin_tx"][:10]}…{r["origin_tx"][-5:]}</a></td>'
             f'<td class="hash"><a href="https://lasna.reactscan.net/search?q={r["reactive_tx"]}" target="_blank" rel="noopener">{r["reactive_tx"][:10]}…{r["reactive_tx"][-5:]}</a></td>'
             f'<td class="hash"><a href="https://sepolia.basescan.org/tx/{r["callback_tx"]}" target="_blank" rel="noopener">{r["callback_tx"][:10]}…{r["callback_tx"][-5:]}</a></td>'
             f'<td>{r["latency_s"]} s</td></tr>\n      ')
html = html.replace("<!-- LATENCY_ROWS -->", rows)
html = html.replace('<span class="v" id="lat-median">—</span>',
                    f'<span class="v" id="lat-median">{stats["median"]:g} s (mean {stats["mean"]:g} s)</span>')
html = html.replace('<span class="v" id="lat-minmax">—</span>',
                    f'<span class="v" id="lat-minmax">{stats["min"]} s / {stats["max"]} s</span>')
open(dash_path, "w").write(html)
print("dashboard updated:", dash_path)
