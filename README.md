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

1. `MockPriceOracle` (Base Sepolia) emits `PriceUpdated(price, timestamp)`
   on every price move.
2. `StopLossReactive` (Lasna) subscribes to that event via the system
   contract (`0x8888…8888`). In `react()` it decodes the price; if it is at
   or below the user's threshold, it requests a callback with
   `SYSTEM.requestCallbackV_1_0(...)`.
3. Reactive Network delivers the callback through the Base Sepolia callback
   proxy (`0x476F44b11F5C942c58f4c8E3d0300E5710743585`) to
   `StopLossExecutor`, which verifies the call twice
   (`onlyServiceProvider` + `onlyCallbackSender`) and records the execution.

**Latency is measurable on-chain:** the origin event carries its block
timestamp through the whole loop, and the executor stores it next to its own
block timestamp. `lastLatency()` returns the full-loop time in seconds
(origin event → reactive tx → callback tx). With Lasna's ~1s blocks and
Base Sepolia's 200ms blocks, the loop is built to land in single-digit
seconds — the demo measures it from explorer timestamps.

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
| `src/MockPriceOracle.sol` | Base Sepolia (84532) | Origin price source |
| `src/StopLossReactive.sol` | Reactive Lasna (5318007) | Subscription + threshold logic + callback request |
| `src/StopLossExecutor.sol` | Base Sepolia (84532) | Authenticated callback recipient, records execution + latency |

Built on [reactive-lib-omni](https://github.com/Reactive-Network/reactive-lib-omni)
(`AbstractReactive`, `AbstractCallback`), Solidity 0.8.29, Foundry.

## Tests

```bash
forge test
```

8 tests cover: subscription on deploy, no-fire above threshold, fire at/below
threshold with exact callback payload, latch + re-arm, `react()` caller
rejection, and executor authentication (accept authentic, reject wrong
sender, reject non-proxy caller). A mock system contract is etched at the
canonical address for the reactive-side tests.

## Deployment

Prerequisites: a deployer funded with Base Sepolia ETH and Lasna lREACT.
Testnet REACT comes from the Reactive faucet contract: send Base Sepolia ETH
to `0x2afaFD298b23b62760711756088F75B7409f5967` (max 5 ETH → 500 REACT) and
lREACT arrives at the same address on Lasna.

```bash
export PRIVATE_KEY=0x...   # testnet deployer

# 1. Origin oracle (Base Sepolia)
forge script script/DeployOracle.s.sol --rpc-url base_sepolia --broadcast --private-key $PRIVATE_KEY

# 2. Reactive contract (Lasna), funded with lREACT
ORACLE=0x... forge script script/DeployReactive.s.sol --rpc-url lasna --broadcast --private-key $PRIVATE_KEY

# 3. Executor (Base Sepolia), funded with ETH for callback billing
REACTIVE=0x... forge script script/DeployExecutor.s.sol --rpc-url base_sepolia --broadcast --private-key $PRIVATE_KEY

# 4. Wire the executor into the reactive contract
cast send $REACTIVE "setExecutor(address)" $EXECUTOR --rpc-url lasna --private-key $PRIVATE_KEY

# 5. Trigger: drop the price through the $90 threshold
cast send $ORACLE "setPrice(uint256)" 8500000000 --rpc-url base_sepolia --private-key $PRIVATE_KEY

# 6. Read the result
cast call $EXECUTOR "lastLatency()(uint256)" --rpc-url base_sepolia
```

Deployment order matters: the executor's authorized sender is immutable, so
the reactive contract must exist first.

## Submission checklist (DoraHacks)

- [ ] Public repo link
- [ ] Deployed addresses: oracle + executor (Base Sepolia), reactive (Lasna)
- [ ] Tx hashes: origin `setPrice` → Lasna reactive tx → Base Sepolia callback tx
- [ ] Demo video under 3 minutes
- [ ] Latency numbers from explorer timestamps

## License

MIT
