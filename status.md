# Reactive Omni Buildathon — status (2026-12-03 ~12:05 WAT)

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

**Remaining for submission (parent/user):** DoraHacks registration + solo check (browser), public repo push, demo video < 3 min. Deadline working assumption 5 Dec 20:00 UTC.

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
- **Tests: 8/8 passing** (`forge test`) — subscription, threshold logic, exact callback payload, latch/re-arm, auth rejections.
- Deploy scripts ready: `script/DeployOracle.s.sol`, `DeployReactive.s.sol`, `DeployExecutor.s.sol` (+ wiring/trigger commands in README).
- Repo committed locally at `~/workspace/reactive-omni/` (not yet pushed public).
- RPCs verified live: Lasna `https://lasna-rpc.rnk.dev/` (chain 5318007, block 9,847,325 at check), Base Sepolia `https://sepolia.base.org` (84532). System contract + Base Sepolia callback proxy both have code.

## Deployer

Fresh testnet-only keypair generated: `0xf7Ab69108871b3cbE63E5a5055346640d6AB9335` (key in `~/workspace/reactive-omni/.env`, mode 600, gitignored). Funded 2026-12-03 with 0.05 Base Sepolia ETH by the user. Balances after deploy: 0.01999 ETH (Base Sepolia), 0.8639 lREACT (Lasna).

## Blockers / what remains

1. ~~Funding~~ DONE 2026-12-03 (user sent 0.05 Base Sepolia ETH).
2. ~~Deploy sequence~~ DONE 2026-12-03 — see Deployment section above. Full loop verified, latency 1s.
3. **DoraHacks registration + submission (browser — parent):** needs account login; also confirm solo eligibility on the live page.
4. **Demo video < 3 min (parent/user):** screen-record the trigger + explorer views. Note: the latch is now triggered; re-arm with `reset()` on StopLossReactive (Lasna, owner = deployer) before re-running the demo trigger.
5. **Public repo push (parent):** local repo is committed and ready.

## Feasibility verdict

**Feasible, preparation-scale.** The full build + tests are done today; remaining work is funding (one user tx or one faucet task) + ~30–45 min of deploys + browser-side registration/video. Nothing here touches ETHGlobal time beyond those two small parent/user steps. Deadline is ~58 hours out (5 Dec 20:00 UTC working deadline), so per instructions nothing has been submitted — reporting back first.

## Honest odds

~300 builds already in (per gate-check). A clean, working, well-documented stop-loss loop with measured latency is a credible mid-field entry, not a favourite. Prize is thin-liquidity REACT. Cost so far: zero.
