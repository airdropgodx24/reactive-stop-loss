# Reactive Stop-Loss

**Tagline:** A stop-loss that lives on-chain — set the level once, and the chain itself closes the position the second the price crosses it. No bot, no keeper, no polling.

**Track:** Every Second Counts

## The problem

Stop-losses usually live off-chain: a bot watches the price and sends a transaction when the level breaks. Bots go down, get rate-limited, run out of gas, or miss the move. For time-sensitive DeFi, the watcher should be the chain itself.

## How it works

Three contracts across two chains:

1. **Price source (Base Sepolia)** emits `PriceUpdated(price, timestamp)` on every price move. Two sources ship with the build:
   - **Real feed:** `ChainlinkPriceAdapter` wraps the official Chainlink ETH/USD feed on Base Sepolia. Anyone can call `poke()` to relay the live answer on-chain as a `PriceUpdated` event, with a `RealPriceRead` provenance record (round id and feed timestamp).
   - **Controlled demo trigger:** `MockPriceOracle`, where the owner sets prices. Real prices do not cross a threshold on cue, so this path exists for repeatable measurement. The downstream contracts are identical on both paths; only the price source differs.
2. **`StopLossReactive` (Reactive Lasna)** subscribes to `PriceUpdated` via the Reactive system contract. In `react()` it decodes the price; at or below the user's threshold it requests a callback. A latch makes one crossing fire exactly one callback; the owner re-arms with `reset()` and moves the level with `setThreshold()`.
3. **`StopLossExecutor` (Base Sepolia)** receives the callback through the Reactive callback proxy, verifies it twice (only the proxy may call; only for callbacks requested by our reactive contract), and records the execution — including the origin event's timestamp next to its own, so full-loop latency is measurable on-chain.

## Proof — the loop ran on the real Chainlink feed

The Chainlink ETH/USD feed on Base Sepolia was verified on-chain before use (`description()` returns "ETH / USD", 8 decimals). With the stop-loss threshold set at $1,600 and ETH trading at $1,523.63, the first `poke()` fired the complete loop:

| Leg | Chain | Tx hash | Block |
|---|---|---|---|
| poke() — PriceUpdated($1,523.63) + RealPriceRead | Base Sepolia | `0x15cf0380f81306b7ff43a122aaf9e94e478d734c5778569632e2a91bb40ed3fa` | 66875812 |
| react() — StopLossTriggered | Lasna | `0xf677cb5f40b3b25a38d89afd63b985c6f2c2b442ec2a5db2debd6d2f02cdb522` | 9850486 |
| executeStopLoss — StopLossExecuted | Base Sepolia | `0xe7cf37a1375bcf7b4edba8be1f7d9832c63a36cd76c9cb811341ccc058187863` | 66875820 |

`executedPrice` on the executor is 152362935318 — the actual Chainlink answer. Full-loop latency: **1 second**.

## Proof — latency measured 10 times

On the controlled path (threshold $90, price dropped to $85), the loop was run 10 times back to back, reset between runs. Latency is `executedAt − originTimestamp` as stored by the executor — on-chain timestamps, not a stopwatch:

- **Median: 1 s** · Mean: 1.1 s · Min: 1 s · Max: 2 s
- Runs (seconds): 1, 1, 1, 2, 1, 1, 1, 1, 1, 1
- All 30 transaction hashes (origin, reactive, callback for every run) are in the repo at `demo/latency-runs-full.csv`.

## Deployed contracts (testnet)

| Contract | Chain | Address |
|---|---|---|
| ChainlinkPriceAdapter | Base Sepolia | `0xC6cB483B6d7b4D4D250c649E7dd25a09a47435dd` |
| StopLossReactive #2 (real feed, $1,600) | Lasna | `0xaaEC8C68f044Cc452311Ae35003598Df1907B89F` |
| StopLossExecutor #2 (real feed) | Base Sepolia | `0xF845cEfb2E615C4Ee8F0fCAb6B9bAFA0A86CAbd2` |
| MockPriceOracle | Base Sepolia | `0x57F4Caf39edb5238806B0dA35eD798c953F83Bcf` |
| StopLossReactive #1 (mock, $90) | Lasna | `0x57F4Caf39edb5238806B0dA35eD798c953F83Bcf` |
| StopLossExecutor #1 (mock) | Base Sepolia | `0xe152003D081E41382C89b72a0a84457891b8E554` |
| Chainlink ETH/USD feed (proxy) | Base Sepolia | `0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1` |

## Live dashboard

`dashboard/index.html` in the repo is a single static page (no backend, no keys) that reads all deployed contracts via public RPC — live Chainlink price, thresholds, trigger/execution state, last latency — and links every proof transaction on the explorers.

## Reproduce it

```bash
forge test        # 11/11 passing
```

Full deploy sequence (adapter or mock oracle → reactive on Lasna → executor → wire → poke/setPrice → read `lastLatency()`) is in the README. Testnet only; the deployer needs Base Sepolia ETH and Lasna lREACT from the Reactive faucet.

## Repo

https://github.com/airdropgodx24/reactive-stop-loss

Demo video: `demo/reactive-stop-loss-demo.mp4` in the repo (118 s) — every hash shown is a real testnet transaction from the runs above.

Built solo. MIT licensed.
