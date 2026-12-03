# Reactive Stop-Loss — Reactive Omni Buildathon

A stop-loss that lives on-chain. Set a price threshold once; when the price
crosses it, the position closes itself. No bot, no keeper, no polling — a
reactive contract on **Reactive Lasna** watches a price oracle on **Base
Sepolia** and fires a callback back to Base Sepolia the moment the threshold
is crossed.

Built for the [Reactive Omni Buildathon](https://blog.reactive.network/reactive-omni-buildathon-thirty-days-to-find-out-what-one-second-buys/)
(track: **Every Second Counts** — time-sensitive DeFi on Base Sepolia with
Lasna in the middle; the same build also fits **Set It and Forget It**).

## How it works

```
Base Sepolia (origin)            Reactive Lasna (5318007)         Base Sepolia (destination)
┌──────────────────┐   event    ┌─────────────────────┐  callback ┌─────────────────────┐
│ MockPriceOracle  │ ─────────► │  StopLossReactive   │ ────────► │  StopLossExecutor   │
│ setPrice() emits │ PriceUpd.  │  react(): price <=  │  via      │  executeStopLoss(): │
│ PriceUpdated     │            │  threshold? fire!   │  proxy    │  records execution  │
└──────────────────┘            └─────────────────────┘           └─────────────────────┘
```

1. A price source (Base Sepolia) emits `PriceUpdated(price, timestamp)`
   on every price move. Two sources ship with this build (see below).
2. `StopLossReactive` (Lasna) subscribes to that event via the system
   contract (`0x8888…8888`). In `react()` it decodes the price; if it is at
   or below the user's threshold, it requests a callback with
   `SYSTEM.requestCallbackV_1_0(...)`.
3. Reactive Network delivers the callback through the Base Sepolia callback
   proxy (`0x476F44b11F5C942c58f4c8E3d0300E5710743585`) to
   `StopLossExecutor`, which verifies the call twice
   (`onlyServiceProvider` + `onlyCallbackSender`) and records the execution.

### Two price sources, one downstream system

- **Real feed — `ChainlinkPriceAdapter`** (Base Sepolia,
  `0xC6cB483B6d7b4D4D250c649E7dd25a09a47435dd`): wraps the official Chainlink
  ETH/USD feed on Base Sepolia
  (`0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1`, verified on-chain:
  `description()` = "ETH / USD", 8 decimals). Anyone can call `poke()` to
  relay the live answer on-chain as the same `PriceUpdated` event, with a
  `RealPriceRead` provenance record (round id + feed timestamp). This path
  runs against a second `StopLossReactive`/`StopLossExecutor` pair with a
  $1,600 threshold; the first poke fired the full loop on the live price
  ($1,523.63) in 1 second. Full hashes: `demo/real-feed/real-feed-proof.md`.
- **Controlled demo trigger — `MockPriceOracle`** (Base Sepolia,
  `0x57F4Caf39edb5238806B0dA35eD798c953F83Bcf`): the owner sets prices, so the
  $90 threshold can be crossed on cue. This path exists for repeatable
  measurement — real prices do not cross a threshold on demand. The
  downstream contracts are byte-identical to the real-feed path; only the
  price source differs.

### Measured latency (10 runs, mock path)

Full-loop latency is measured on-chain by the executor
(`executedAt − originTimestamp`, both block timestamps carried through the
loop — not a stopwatch). Ten consecutive runs, reset between runs:

| Metric | Value |
|---|---|
| Median | **1 s** |
| Mean | 1.1 s |
| Min / Max | 1 s / 2 s |
| Runs | 1, 1, 1, 2, 1, 1, 1, 1, 1, 1 (seconds) |

Every run's origin, reactive, and callback tx hashes:
`demo/latency-runs-full.csv`. The real-feed loop also landed in 1 s.

**Latency is measurable on-chain:** the origin event carries its block
timestamp through the whole loop, and the executor stores it next to its own
block timestamp. `lastLatency()` returns the full-loop time in seconds
(origin event → reactive tx → callback tx). Measured over 10 consecutive
runs: **median 1 s, mean 1.1 s, min 1 s, max 2 s** (see below).

Safety properties:

- One crossing fires exactly one callback (latch); the owner re-arms with
  `reset()` and can move the level with `setThreshold()`.
- `react()` rejects every caller except the system contract; the executor
  rejects every caller except the callback proxy, and every callback not
  requested by our reactive contract.
- Both contracts expose `coverDebt()` so anyone can restart them by funding.

## Contracts

| Contract | Chain | Role |
|---|---|---|
| `src/ChainlinkPriceAdapter.sol` | Base Sepolia (84532) | Real-feed source: relays Chainlink ETH/USD as `PriceUpdated` |
| `src/MockPriceOracle.sol` | Base Sepolia (84532) | Controlled demo price source |
| `src/StopLossReactive.sol` | Reactive Lasna (5318007) | Subscription + threshold logic + callback request |
| `src/StopLossExecutor.sol` | Base Sepolia (84532) | Authenticated callback recipient, records execution + latency |

Deployed instances:

| Instance | Address |
|---|---|
| ChainlinkPriceAdapter | `0xC6cB483B6d7b4D4D250c649E7dd25a09a47435dd` |
| StopLossReactive #2 (real feed, $1,600) | `0xaaEC8C68f044Cc452311Ae35003598Df1907B89F` |
| StopLossExecutor #2 (real feed) | `0xF845cEfb2E615C4Ee8F0fCAb6B9bAFA0A86CAbd2` |
| MockPriceOracle | `0x57F4Caf39edb5238806B0dA35eD798c953F83Bcf` |
| StopLossReactive #1 (mock, $90) | `0x57F4Caf39edb5238806B0dA35eD798c953F83Bcf` |
| StopLossExecutor #1 (mock) | `0xe152003D081E41382C89b72a0a84457891b8E554` |

A live dashboard (`dashboard/index.html`, static, no backend) reads all of
the above via public RPC and links every proof transaction.

Built on [reactive-lib-omni](https://github.com/Reactive-Network/reactive-lib-omni)
(`AbstractReactive`, `AbstractCallback`), Solidity 0.8.29, Foundry.

## Tests

```bash
forge test
```

11 tests cover: subscription on deploy, no-fire above threshold, fire at/below
threshold with exact callback payload, latch + re-arm, `react()` caller
rejection, executor authentication (accept authentic, reject wrong sender,
reject non-proxy caller), and the adapter's real-price relay, invalid-answer
rejection, and live read. A mock system contract is etched at the canonical
address for the reactive-side tests; a mock aggregator stands in for
Chainlink in the adapter tests.

## Deployment

Prerequisites: a deployer funded with Base Sepolia ETH and Lasna lREACT.
Testnet REACT comes from the Reactive faucet contract: send Base Sepolia ETH
to `0x2afaFD298b23b62760711756088F75B7409f5967` (max 5 ETH → 500 REACT) and
lREACT arrives at the same address on Lasna.

```bash
export PRIVATE_KEY=0x...   # testnet deployer

# 1a. Real-feed source (Base Sepolia): Chainlink ETH/USD adapter
forge script script/DeployAdapter.s.sol --rpc-url base_sepolia --broadcast --private-key $PRIVATE_KEY

# 1b. Or the controlled demo source (Base Sepolia): mock oracle
forge script script/DeployOracle.s.sol --rpc-url base_sepolia --broadcast --private-key $PRIVATE_KEY

# 2. Reactive contract (Lasna), funded with lREACT. ORACLE = the price
#    source from step 1 (adapter or mock); THRESHOLD in 1e8 scale.
ORACLE=0x... THRESHOLD=160000000000 forge script script/DeployReactive.s.sol --rpc-url lasna --broadcast --private-key $PRIVATE_KEY

# 3. Executor (Base Sepolia), funded with ETH for callback billing
REACTIVE=0x... forge script script/DeployExecutor.s.sol --rpc-url base_sepolia --broadcast --private-key $PRIVATE_KEY

# 4. Wire the executor into the reactive contract
cast send $REACTIVE "setExecutor(address)" $EXECUTOR --rpc-url lasna --private-key $PRIVATE_KEY

# 5a. Real path: relay the live Chainlink price (fires if <= threshold)
cast send $ADAPTER "poke()" --rpc-url base_sepolia --private-key $PRIVATE_KEY

# 5b. Mock path: drop the price through the $90 threshold
cast send $ORACLE "setPrice(uint256)" 8500000000 --rpc-url base_sepolia --private-key $PRIVATE_KEY

# 6. Read the result
cast call $EXECUTOR "lastLatency()(uint256)" --rpc-url base_sepolia
```

Deployment order matters: the executor's authorized sender is immutable, so
the reactive contract must exist first.

## Submission checklist (DoraHacks)

- [x] Public repo link
- [x] Deployed addresses: adapter + oracle + executors (Base Sepolia), reactives (Lasna)
- [x] Tx hashes: real-feed loop (poke → reactive → callback) + 10 measured mock loops
- [x] Demo video under 3 minutes (`demo/reactive-stop-loss-demo.mp4`, 118 s)
- [x] Latency numbers from on-chain timestamps (median 1 s over 10 runs)
- [x] Live dashboard (`dashboard/index.html`)

## License

MIT
