#!/usr/bin/env python3
"""Build the Reactive Stop-Loss demo video from real run artifacts.

Sources (all real, on-chain):
- demo/real-feed/ poke receipt + reactive/executor logs (Chainlink loop)
- demo/latency-runs-full.csv (10 measured mock-path runs)
Renders terminal-style PNG frames with PIL, encodes with ffmpeg.
"""
import csv, os, re, statistics, subprocess, sys

BASE = os.path.expanduser("~/workspace/reactive-omni")
DEMO = os.path.join(BASE, "demo")
RF = os.path.join(DEMO, "real-feed")
FRAMES = os.path.join(DEMO, "frames")
os.makedirs(FRAMES, exist_ok=True)

def read(p):
    return open(p).read() if os.path.exists(p) else ""

def tx_of(text):
    m = re.search(r"transactionHash[\"':\s]+(0x[0-9a-f]{64})", text)
    return m.group(1) if m else ""

poke_tx = tx_of(read(os.path.join(RF, "poke1-receipt.txt")))
rf_reactive_tx = tx_of(read(os.path.join(RF, "reactive2-logs.txt")))
rf_callback_tx = tx_of(read(os.path.join(RF, "executor2-logs.txt")))

runs = list(csv.DictReader(open(os.path.join(DEMO, "latency-runs-full.csv"))))
lats = [int(r["latency_s"]) for r in runs]
median = statistics.median(lats); mean = round(statistics.mean(lats), 2)
mn, mx = min(lats), max(lats)
r1 = runs[0]

print("poke:", poke_tx)
print("rf reactive:", rf_reactive_tx)
print("rf callback:", rf_callback_tx)
print("latencies:", lats, "median", median, "mean", mean, "min", mn, "max", mx)
missing = [n for n, v in [("poke_tx", poke_tx), ("rf_reactive_tx", rf_reactive_tx),
                          ("rf_callback_tx", rf_callback_tx)] if not v]
if missing or len(runs) != 10:
    print("MISSING:", missing, "runs:", len(runs), "— refusing to build with fake data.")
    sys.exit(1)

from PIL import Image, ImageDraw, ImageFont

W, H = 1280, 720
BG = (13, 17, 23); FG = (201, 209, 217); GREEN = (63, 185, 80)
CYAN = (88, 166, 255); DIM = (110, 118, 129); YELLOW = (210, 153, 34)
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
MONO_B = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"

def frame(idx, title, lines):
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, W, 64], fill=(22, 27, 34))
    d.ellipse([24, 22, 44, 42], fill=(255, 95, 86))
    d.ellipse([56, 22, 76, 42], fill=(255, 189, 46))
    d.ellipse([88, 22, 108, 42], fill=(39, 201, 63))
    d.text((140, 18), title, font=ImageFont.truetype(MONO_B, 26), fill=FG)
    y = 110
    for ln in lines:
        text, color = ln[0], ln[1]
        size = ln[2] if len(ln) > 2 else 24
        d.text((60, y), text, font=ImageFont.truetype(MONO_B if size >= 30 else MONO, size), fill=color)
        y += int(size * 1.55)
    d.text((60, H - 48), "Reactive Stop-Loss — Reactive Omni Buildathon (testnet demo)",
           font=ImageFont.truetype(MONO, 18), fill=DIM)
    path = os.path.join(FRAMES, f"frame-{idx:02d}.png")
    img.save(path)
    return path

frames = []
frames.append((frame(1, "reactive-stop-loss — demo", [
    ("", FG),
    ("REACTIVE STOP-LOSS", GREEN, 54),
    ("", FG),
    ("A stop-loss that lives on-chain.", FG, 28),
    ("No bot. No keeper. No polling.", FG, 28),
    ("", FG),
    ("Reactive Omni Buildathon — Every Second Counts", CYAN, 24),
    ("", FG),
    ("Real Chainlink prices. Measured latency. Live dashboard.", DIM, 22),
    ("Every hash in this video is a real testnet transaction.", DIM, 22),
]), 7))

frames.append((frame(2, "how it works", [
    ("Price source (Base Sepolia) emits PriceUpdated", FG),
    ("        │", DIM),
    ("        ▼", DIM),
    ("StopLossReactive (Lasna) — subscribed, always watching", FG),
    ("        │  price <= threshold? fire callback", DIM),
    ("        ▼", DIM),
    ("StopLossExecutor (Base Sepolia) — executes, records latency", FG),
    ("", FG),
    ("Two price sources, identical downstream contracts:", CYAN),
    ("  1. Chainlink ETH/USD via ChainlinkPriceAdapter (real)", FG),
    ("  2. MockPriceOracle (controlled, for measurement)", FG),
]), 12))

frames.append((frame(3, "the real feed — verified on-chain", [
    ("$ cast call $FEED 'description()(string)'", GREEN),
    ('"ETH / USD"', FG),
    ("$ cast call $FEED 'latestRoundData()'", GREEN),
    ("answer: 152362935318   →   $1,523.63", FG),
    ("", FG),
    ("Feed: 0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1", FG, 20),
    ("Adapter: 0xC6cB483B6d7b4D4D250c649E7dd25a09a47435dd", FG, 20),
    ("", FG),
    ("poke() relays the live answer on-chain as PriceUpdated.", YELLOW),
    ("Stop-loss threshold on this path: $1,600.00", YELLOW),
]), 12))

frames.append((frame(4, "real-feed loop — leg 1: poke", [
    ("$ cast send $ADAPTER 'poke()' --rpc-url base_sepolia", GREEN),
    ("", FG),
    ("PriceUpdated($1,523.63) + RealPriceRead emitted", FG),
    ("(round id + feed timestamp recorded for provenance)", DIM),
    ("", FG),
    ("transactionHash:", DIM),
    (poke_tx, FG, 20),
    ("", FG),
    ("$1,523.63 <= $1,600 threshold — the stop-loss should fire.", YELLOW),
    ("Nobody polls. The reactive contract is subscribed.", YELLOW),
]), 11))

frames.append((frame(5, "real-feed loop — leg 2: Lasna reacts", [
    ("StopLossReactive.react() decoded the real price,", FG),
    ("saw $1,523.63 <= $1,600, latched, requested callback.", FG),
    ("StopLossTriggered emitted on Lasna.", FG),
    ("", FG),
    ("transactionHash:", DIM),
    (rf_reactive_tx, FG, 20),
]), 10))

frames.append((frame(6, "real-feed loop — leg 3: callback executes", [
    ("Delivered via the Base Sepolia callback proxy.", FG),
    ("Dual auth checks pass. StopLossExecuted emitted.", FG),
    ("", FG),
    ("transactionHash:", DIM),
    (rf_callback_tx, FG, 20),
    ("", FG),
    ("executedPrice: 152362935318  ($1,523.63 — the real answer)", FG),
    ("lastLatency(): 1 second", GREEN, 30),
]), 11))

frames.append((frame(7, "latency — measured 10 times", [
    ("Same loop, mock oracle, threshold $90, price $85.", FG),
    ("Reset between runs. Latency read from the executor:", FG),
    ("executedAt − originTimestamp, both on-chain.", DIM),
    ("", FG),
    ("runs: " + "  ".join(f"{l}s" for l in lats), CYAN, 26),
    ("", FG),
    (f"median {median:g}s · mean {mean:g}s · min {mn}s · max {mx}s", GREEN, 32),
    ("", FG),
    ("Every run's three tx hashes are in the repo (demo/).", DIM),
]), 12))

frames.append((frame(8, "one measured run, end to end (run 1 of 10)", [
    ("Origin  (Base Sepolia):", CYAN),
    (r1["origin_tx"], FG, 20),
    ("Reactive (Lasna):", CYAN),
    (r1["reactive_tx"], FG, 20),
    ("Callback (Base Sepolia):", CYAN),
    (r1["callback_tx"], FG, 20),
    ("", FG),
    (f"latency: {r1['latency_s']}s   executedPrice: $85.00   count: {r1['execution_count']}", FG),
]), 11))

frames.append((frame(9, "safety properties", [
    ("· One crossing fires exactly one callback (latch).", FG),
    ("· Owner re-arms with reset(), moves level with setThreshold().", FG),
    ("· react() rejects every caller except the system contract.", FG),
    ("· Executor rejects non-proxy callers and foreign senders.", FG),
    ("· coverDebt() lets anyone restart a stalled contract.", FG),
    ("", FG),
    ("11/11 Foundry tests passing (8 core + 3 adapter).", GREEN),
]), 10))

frames.append((frame(10, "verify it yourself", [
    ("Live dashboard — reads the contracts via public RPC,", FG),
    ("no backend, no keys:", FG),
    ("", FG),
    ("Repo: github.com/airdropgodx24/reactive-stop-loss", GREEN),
    ("Dashboard: reactive-stop-loss-dashboard.netlify.app", GREEN),
    ("", FG),
    ("Adapter:  0xC6cB483B6d7b4D4D250c649E7dd25a09a47435dd", FG, 20),
    ("Reactive: 0xaaEC8C68f044Cc452311Ae35003598Df1907B89F", FG, 20),
    ("Executor: 0xF845cEfb2E615C4Ee8F0fCAb6B9bAFA0A86CAbd2", FG, 20),
    ("", FG),
    ("Testnet only. MIT.", DIM),
]), 11))

frames.append((frame(11, "the live dashboard", [
    ("reactive-stop-loss-dashboard.netlify.app", GREEN, 28),
    ("", FG),
    ("· Live Chainlink ETH/USD price, refreshing every 15s", FG),
    ("· Both paths: threshold, trigger state, executions", FG),
    ("· Last measured latency, straight from the executor", FG),
    ("· The real-feed proof loop, linked to explorers", FG),
    ("· All 10 measured runs, every hash clickable", FG),
    ("", FG),
    ("Vanilla JS over public RPC. No backend. No keys.", CYAN),
    ("Open it now — it is reading the live contracts.", CYAN),
]), 16))

frames.append((frame(12, "reproduce it", [
    ("$ git clone https://github.com/airdropgodx24/reactive-stop-loss", GREEN, 20),
    ("$ cd reactive-stop-loss && forge test", GREEN),
    ("11 passed; 0 failed", FG),
    ("", FG),
    ("$ cast call $EXECUTOR 'lastLatency()(uint256)'", GREEN),
    ("1", FG),
    ("", FG),
    ("Deploy scripts, .env.example and the full run record", FG),
    ("are in the repo (status.md, demo/).", FG),
]), 16))

frames.append((frame(13, "reactive stop-loss", [
    ("", FG),
    ("REACTIVE STOP-LOSS", GREEN, 54),
    ("", FG),
    ("The chain watches, so you do not have to.", FG, 30),
    ("", FG),
    ("Real prices. One-second reactions. Verified on-chain.", CYAN),
    ("", FG),
    ("github.com/airdropgodx24/reactive-stop-loss", FG),
    ("reactive-stop-loss-dashboard.netlify.app", FG),
    ("", FG),
    ("Reactive Omni Buildathon — Every Second Counts", DIM),
]), 13))

total = sum(s for _, s in frames)
print(f"frames: {len(frames)}, total duration: {total}s")
assert total < 180

concat = os.path.join(DEMO, "frames.txt")
with open(concat, "w") as f:
    for path, secs in frames:
        f.write(f"file '{path}'\nduration {secs}\n")
    f.write(f"file '{frames[-1][0]}'\n")

out = os.path.join(DEMO, "reactive-stop-loss-demo.mp4")
r = subprocess.run(["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", concat,
                    "-vf", "fps=30,format=yuv420p", "-c:v", "libx264", "-preset", "medium",
                    "-movflags", "+faststart", out], capture_output=True, text=True)
if r.returncode:
    print(r.stderr[-1200:]); sys.exit(r.returncode)
probe = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration,size",
                        "-of", "default=noprint_wrappers=1", out], capture_output=True, text=True)
print(probe.stdout)
print("video:", out)
