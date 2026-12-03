// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @title MockPriceOracle
/// @notice Minimal price feed standing in for a DEX/oracle price source on the origin chain.
///         Every price change emits `PriceUpdated`, which is the event the reactive
///         stop-loss contract on Reactive Lasna subscribes to.
/// @dev Origin chain for this build: Base Sepolia (chain ID 84532).
contract MockPriceOracle {
    /// @notice Emitted on every price update. No indexed params, so both values
    ///         arrive in `LogRecord.data` on the Reactive side.
    /// @param price The new price (scaled by 1e8, e.g. 100_00000000 = $100.00).
    /// @param timestamp Origin-chain block timestamp of the update (for latency measurement).
    event PriceUpdated(uint256 price, uint256 timestamp);

    address public immutable owner;
    uint256 public price;
    uint256 public updatedAt;

    error NotOwner();

    constructor(uint256 initialPrice_) {
        owner = msg.sender;
        price = initialPrice_;
        updatedAt = block.timestamp;
    }

    /// @notice Push a new price. In production this would be a DEX pool / oracle
    ///         update; here the owner simulates market moves.
    function setPrice(uint256 newPrice_) external {
        if (msg.sender != owner) revert NotOwner();
        price = newPrice_;
        updatedAt = block.timestamp;
        emit PriceUpdated(newPrice_, block.timestamp);
    }

    function getPrice() external view returns (uint256, uint256) {
        return (price, updatedAt);
    }
}
