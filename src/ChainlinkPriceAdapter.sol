// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @notice Minimal AggregatorV3 interface (subset used here).
interface IAggregatorV3 {
    function decimals() external view returns (uint8);
    function description() external view returns (string memory);
    function latestRoundData()
        external
        view
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound);
}

/// @title ChainlinkPriceAdapter
/// @notice Bridges a real Chainlink price feed into the Reactive Stop-Loss
///         system. Anyone can call `poke()`: it reads the live Chainlink
///         ETH/USD answer on Base Sepolia and re-emits it as the same
///         `PriceUpdated(price, timestamp)` event the MockPriceOracle emits,
///         so the identical StopLossReactive contract on Lasna can subscribe
///         to real prices with no code changes.
/// @dev The emitted event timestamp is the poke transaction's block
///      timestamp (when the price entered this system), keeping the
///      executor's latency metric consistent with the mock path. The feed's
///      own `updatedAt` (when Chainlink published the answer) is recorded
///      separately in `RealPriceRead` and `lastFeedUpdatedAt` for provenance.
///      Feed: Chainlink ETH/USD proxy on Base Sepolia,
///      0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1 (verified on-chain:
///      description "ETH / USD", 8 decimals).
contract ChainlinkPriceAdapter {
    /// @notice Same signature as MockPriceOracle.PriceUpdated — this is what
    ///         the reactive contract subscribes to.
    event PriceUpdated(uint256 price, uint256 timestamp);

    /// @notice Provenance record for every real-feed read relayed on-chain.
    event RealPriceRead(uint80 roundId, uint256 price, uint256 feedUpdatedAt, uint256 pokedAt);

    IAggregatorV3 public immutable feed;

    uint256 public lastPrice;
    uint256 public lastFeedUpdatedAt;
    uint256 public lastPokeAt;
    uint80 public lastRoundId;
    uint256 public pokeCount;

    error InvalidAnswer();

    constructor(address feed_) {
        feed = IAggregatorV3(feed_);
    }

    /// @notice Relay the current Chainlink answer on-chain as a
    ///         `PriceUpdated` event. Permissionless: in production a keeper
    ///         or the feed's own update cadence would drive this; here any
    ///         caller can push the live price into the system.
    function poke() external returns (uint256 price) {
        (uint80 roundId, int256 answer,, uint256 updatedAt,) = feed.latestRoundData();
        if (answer <= 0) revert InvalidAnswer();
        price = uint256(answer);
        lastPrice = price;
        lastFeedUpdatedAt = updatedAt;
        lastRoundId = roundId;
        lastPokeAt = block.timestamp;
        pokeCount++;
        emit PriceUpdated(price, block.timestamp);
        emit RealPriceRead(roundId, price, updatedAt, block.timestamp);
    }

    /// @notice Direct live read from the Chainlink feed (no state change).
    function latestPrice() external view returns (uint256 price, uint256 feedUpdatedAt) {
        (, int256 answer,, uint256 updatedAt,) = feed.latestRoundData();
        if (answer <= 0) revert InvalidAnswer();
        return (uint256(answer), updatedAt);
    }
}
