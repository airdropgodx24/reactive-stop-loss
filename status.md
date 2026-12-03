# Reactive Omni Buildathon — status (2026-12-03 ~12:40 WAT)

## Upgrades (DONE 2026-12-03 ~12:20–12:40 WAT)

1. **Real Chainlink feed path.** Feed verified on-chain first:
   `0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1` — description "ETH / USD",
   8 decimals, live answer 152362935318 ($1,523.63), aggregator
   `0xa24A68DD788e1D7eb4CA517765CFb2b7e217e7a3`.
   - `ChainlinkPriceAdapter` (Base Sepolia) `0xC6cB483B6d7b4D4D250c649E7dd25a09a47435dd`,
     deploy tx `0x327790a93ef58354453d10fd3d0b8f1cc8d042a1e4b27efb509200ca4cb4ecbc`.
   - `StopLossReactive #2` (Lasna, threshold $1,600, funded 0.5 lREACT)
     `0xaaEC8C68f044Cc452311Ae35003598Df1907B89F`, deploy tx
     `0x0c0c69422d9b8f8f3bb86d8fc0fcd8316898dcdbd561787e4b50a9cec03e1367`.
   - `StopLossExecutor #2` (Base Sepolia, funded 0.01 ETH)
     `0xF845cEfb2E615C4Ee8F0fCAb6B9bAFA0A86CAbd2`, deploy tx
     `0xc5e1962c5374bdc4a62a6827196c228470438ae0bac255cae6953138ab1e6a6f`.
   - Wiring `setExecutor` tx `0x1381eecbd6e925b88273dfc80b4b97f714acdec84c62c45cbc56d8bfdd13fcdc` (Lasna).
   - **Real-feed loop fired on first poke** (ETH $1,523.63 ≤ $1,600):
     poke `0x15cf0380f81306b7ff43a122aaf9e94e478d734c5778569632e2a91bb40ed3fa` (block 66875812) →
     reactive `0xf677cb5f40b3b25a38d89afd63b985c6f2c2b442ec2a5db2debd6d2f02cdb522` (Lasna 9850486) →
     callback `0xe7cf37a1375bcf7b4edba8be1f7d9832c63a36cd76c9cb811341ccc058187863` (block 66875820).
     Latency 1 s; executedPrice = 152362935318 (the real Chainlink answer).
     Record: `demo/real-feed/real-feed-proof.md`.
2. **10-run latency stats (mock path).** Latencies: 1,1,1,2,1,1,1,1,1,1 s →
   **median 1 s, mean 1.1 s, min 1 s, max 2 s**. All 30 tx hashes matched by
   originTimestamp in `demo/latency-runs-full.csv` (raw receipts in
   `demo/latency/`). Note: Base Sepolia public RPC caps eth_getLogs at a
   200-block range — executor logs were fetched in chunks.
3. **Live dashboard:** `dashboard/index.html` — static, reads both paths +
   Chainlink feed via public RPC (sepolia.base.org, lasna-rpc.rnk.dev),
   15 s refresh, links all proof txs (BaseScan + lasna.reactscan.net).
   Parent to host.
4. **Demo video:** `demo/reactive-stop-loss-demo.mp4` — 118 s, 1.0 MB,
   10 frames built only from real run artifacts (real-feed loop + stats).
   Generator: `demo/make-video.py`.
5. **Submission text:** `submission.md` ready for DoraHacks (parent submits
   after user review). Tests now **11/11** (8 core + 3 adapter).
6. Note: the earlier single demo re-run script (`demo/run-demo.sh`) hung on a
   slow RPC call after step 2 and was killed; its reset + setPrice($100)
   landed (reset tx `0x0925cc6091593c3c134a744d00225198144704146e35e33260d5e60ec41003a7`,
   setPrice $100 tx `0xac93341714025aae77afe860a958961a8f1e6f348de328f9c66e12b9e2789283`),
   leaving a clean state that the 10-run loop then used. Registration on
   DoraHacks confirmed done by parent (track Every Second Counts); repo
   public at https://github.com/airdropgodx24/reactive-stop-loss (parent
   pushed; local commits since then are NOT pushed yet).

## Deployment (DONE 2026-12-03 ~12:02 WAT — full loop verified on-chain)

Deployer `0xf7Ab69108871b3cbE63E5a5055346640d6AB9335` funded with 0.05 Base Sepolia ETH by the user; sequence run 2026-12-03 12:00–12:03 WAT.

| Step | Chain | Tx hash | Block |
|---|---|---|---|
| Deploy MockPriceOracle → `0x57F4Caf39edb5238806B0dA35eD798c953F83Bcf` | Base Sepolia (84532) | `0xaadc57425c8d4dccce4795f39cf2247cce173eb44ed88f065b88d405aebbdcd9` | 66869026 |
| Faucet: 0.02 ETH → `0x2afaFD298b23b62760711756088F75B7409f5967` (2 lREACT received on Lasna) | Base Sepolia | `0x836893971978a52c8df9507244d14b2dd59d7576784dd0e780f412e7b316f5c9` | 66869071 |
| Deploy StopLossReactive → `0x57F4Caf39edb5238806B0dA35eD798c953F83Bcf` (funded 1 lREACT) | Lasna (5318007) | `0xa53fe81484ac963eae648e8fc16d8fb4d5be5a140bf95c13e1f34f8457e011ff` | 9849256 |
| Deploy StopLossExecutor → `0xe152003D081E41382C89b72a0a84457891b8E554` (funded 0.01 ETH) | Base Sepolia | `0x08c6c588f77db43811bba4bcb58cca997c65a52ac833a6fa8af102f6473f5337` | 66869278 |
| Wire `setExecutor(0xe152…E554)` | Lasna | `0xa06c56b613ab193f38720c25231e952f75c9716a4fc9eab067e759026519b040` | 9849283 |

**The loop (trigger `setPrice(85e8)` — $85.00 through the $90.00 threshold):**

| Leg | Chain | Tx hash | Block | Timestamp (WAT) |
|---|---|---|---|---|
| 1. Origin `PriceUpdated` | Base Sepolia | `0x3bf5d9e4d937dda080b3f5c1391ef83b27fdd18e4e96ae0b22ea03bf3689269d` | 66869452 | 2026-12-03 12:02:39 |
| 2. Reactive `react()` → `StopLossTriggered` | Lasna | `0x00e2ada69eddaa035ccc546ce0f7fe93f521d09fb2a6ad07d61407929580fca4` | 9849305 | 2026-12-03 12:02:38* |
| 3. Callback `executeStopLoss` → `StopLossExecuted` | Base Sepolia | `0xbaf748f44338ba5fb13202c5267e6dbb6400df01b3677f0fc9ca8e65efcb0ff3` | 66869459 | 2026-12-03 12:02:40 |

**Measured latency: `lastLatency()` = 1 second** (origin ts 1796295759 → executed ts 1796295760; callback landed 7 Base Sepolia blocks after the origin event). *Honest note: the Lasna block timestamp (1796295758) reads 1s earlier than the origin timestamp it carried (1796295759) — the two chains' clocks differ by ~1s at this granularity; the executor's own origin→callback measure is 1s.

Verified state after the loop: `triggered=true`, `triggerCount=1`, `lastTriggerPrice=8500000000`, `executed=true`, `executionCount=1`, `executedPrice=8500000000`.

Balances after deploy: deployer 0.01999 ETH (Base Sepolia) + 0.8639 lREACT (Lasna); StopLossReactive 0.9775 lREACT; StopLossExecutor 0.009999 ETH.

**Remaining for submission (parent/user):** DoraHacks build submission
(registration done; `submission.md` ready), push latest local commits to the
public repo, host `dashboard/index.html`, upload demo video
(`demo/reactive-stop-loss-demo.mp4`, 118 s). Deadline 5 Dec 21:00 WAT.

## Verified rules (official sources, re-checked 3 Dec)

- **Deadline:** 5 Dec 2026. Gate-check recorded 20:00 UTC; blog says "runs until December 5th"; Eventbrite listing ends 2026-12-06T04:00:00-08:00 (= 6 Dec 12:00 UTC). DoraHacks page itself could not be text-fetched (HTTP 405), so the exact closing hour is unverified — working deadline used: **5 Dec 20:00 UTC (21:00 WAT)**.
- **Free:** yes. DoraHacks registration free; builds on testnets (Lasna, Base Sepolia, Unichain Sepolia), faucet-funded. Nothing asks for payment/deposit/stake.
- **Nigeria:** no restriction stated; worldwide online.
- **Solo:** no team requirement found in the blog/rules text; DoraHacks page unreachable via text fetch, so solo eligibility is *not explicitly verified* — needs a browser check at registration.
- **Prizes:** $5,500 USD-denominated, paid in REACT. Every Second Counts $2,000/$250; Set It and Forget It $2,000/$250; Reactive Meets AI $1,000. REACT thin (~$0.00172, ~$13–48k/day volume at gate-check).
- **Submission requires:** public open-source repo, deployed contract addresses, tx hashes showing the full origin-event → callback loop, demo video < 3 min. Judging: Execution (on-chain reactive txs + callbacks required, else not scored), Integration, Usefulness, Craft.
- **Testnet suffices:** yes for Every Second Counts (Lasna testnet mandated); other tracks allow Lasna or mainnet. This build is testnet-only.

## Build (done)

**Reactive Stop-Loss** — track: Every Second Counts (also fits Set It and Forget It).

- `src/MockPriceOracle.sol` — Base Sepolia origin; `setPrice()` emits `PriceUpdated(price, timestamp)`.
- `src/StopLossReactive.sol` — Lasna; subscribes via system contract `0x8888…8888`; on price ≤ threshold requests callback via `requestCallbackV_1_0`; latch + owner reset/threshold setters; `coverDebt()`.
- `src/StopLossExecutor.sol` — Base Sepolia `AbstractCallback` recipient (proxy `0x476F44b11F5C942c58f4c8E3d0300E5710743585`); dual auth guards; records execution + `lastLatency()` (full-loop seconds).
- Library: `Reactive-Network/reactive-lib-omni` cloned to `lib/reactive`. Foundry 1.10.0, solc 0.8.29.
- **Tests: 11/11 passing** (`forge test`) — subscription, threshold logic, exact callback payload, latch/re-arm, auth rejections, adapter relay/invalid-answer/live-read.
- Deploy scripts ready: `script/DeployOracle.s.sol`, `DeployReactive.s.sol`, `DeployExecutor.s.sol` (+ wiring/trigger commands in README).
- Repo committed locally at `~/workspace/reactive-omni/` (not yet pushed public).
- RPCs verified live: Lasna `https://lasna-rpc.rnk.dev/` (chain 5318007, block 9,847,325 at check), Base Sepolia `https://sepolia.base.org` (84532). System contract + Base Sepolia callback proxy both have code.

## Deployer

Fresh testnet-only keypair generated: `0xf7Ab69108871b3cbE63E5a5055346640d6AB9335` (key in `~/workspace/reactive-omni/.env`, mode 600, gitignored). Funded 2026-12-03 with 0.05 Base Sepolia ETH by the user. Balances after deploy: 0.01999 ETH (Base Sepolia), 0.8639 lREACT (Lasna).

## Blockers / what remains

1. ~~Funding~~ DONE 2026-12-03 (user sent 0.05 Base Sepolia ETH).
2. ~~Deploy sequence~~ DONE 2026-12-03 — see Deployment section above. Full loop verified, latency 1s.
3. ~~DoraHacks registration~~ DONE (parent, 3 Dec; track Every Second Counts).
   Build submission still to do — parent, after user review of `submission.md`.
4. ~~Demo video~~ DONE 2026-12-03 — `demo/reactive-stop-loss-demo.mp4` (118 s).
5. **Public repo push:** initial push done by parent; latest local commits
   (adapter, dashboard, demo artifacts, docs) still to push — parent.

## Feasibility verdict

**Feasible, preparation-scale.** The full build + tests are done today; remaining work is funding (one user tx or one faucet task) + ~30–45 min of deploys + browser-side registration/video. Nothing here touches ETHGlobal time beyond those two small parent/user steps. Deadline is ~58 hours out (5 Dec 20:00 UTC working deadline), so per instructions nothing has been submitted — reporting back first.

## Honest odds

~300 builds already in (per gate-check). A clean, working, well-documented stop-loss loop with measured latency is a credible mid-field entry, not a favourite. Prize is thin-liquidity REACT. Cost so far: zero.
