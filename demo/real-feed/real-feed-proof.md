# Real-feed loop proof (2026-12-03)

Chainlink ETH/USD feed (Base Sepolia proxy): 0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1
Verified on-chain before use: description "ETH / USD", decimals 8,
latestRoundData answer 152362935318 ($1,523.63), aggregator 0xa24A68DD788e1D7eb4CA517765CFb2b7e217e7a3.

| Item | Address / tx |
|---|---|
| ChainlinkPriceAdapter (Base Sepolia) | 0xC6cB483B6d7b4D4D250c649E7dd25a09a47435dd |
| Adapter deploy tx | 0x327790a93ef58354453d10fd3d0b8f1cc8d042a1e4b27efb509200ca4cb4ecbc |
| StopLossReactive #2 (Lasna, threshold $1,600) | 0xaaEC8C68f044Cc452311Ae35003598Df1907B89F |
| Reactive #2 deploy tx | 0x0c0c69422d9b8f8f3bb86d8fc0fcd8316898dcdbd561787e4b50a9cec03e1367 |
| StopLossExecutor #2 (Base Sepolia) | 0xF845cEfb2E615C4Ee8F0fCAb6B9bAFA0A86CAbd2 |
| Executor #2 deploy tx | 0xc5e1962c5374bdc4a62a6827196c228470438ae0bac255cae6953138ab1e6a6f |
| setExecutor wiring tx (Lasna) | 0x1381eecbd6e925b88273dfc80b4b97f714acdec84c62c45cbc56d8bfdd13fcdc |

## The real-feed loop (poke with live ETH at $1,523.63, threshold $1,600 → fires)

| Leg | Chain | Tx hash | Block |
|---|---|---|---|
| 1. Adapter poke() — PriceUpdated($1,523.63) + RealPriceRead | Base Sepolia | 0x15cf0380f81306b7ff43a122aaf9e94e478d734c5778569632e2a91bb40ed3fa | 66875812 |
| 2. Reactive react() — StopLossTriggered(152362935318, 160000000000, 1796297031, 1796297031) | Lasna | 0xf677cb5f40b3b25a38d89afd63b985c6f2c2b442ec2a5db2debd6d2f02cdb522 | 9850486 |
| 3. Callback executeStopLoss — StopLossExecuted | Base Sepolia | 0xe7cf37a1375bcf7b4edba8be1f7d9832c63a36cd76c9cb811341ccc058187863 | 66875820 |

Measured latency: lastLatency() = 1 second (origin ts 1796297031 → executed ts 1796297032).
executedPrice = 152362935318 (the real Chainlink answer). executionCount = 1, triggerCount = 1.
