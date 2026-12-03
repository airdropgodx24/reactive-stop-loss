// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {AbstractCallback} from "@reactive/src/base/AbstractCallback.sol";

/// @title StopLossExecutor
/// @notice Destination-side contract on Base Sepolia. When the reactive
///         stop-loss on Lasna sees the price cross the threshold, Reactive
///         Network delivers a callback here through the Base Sepolia callback
///         proxy, and this contract closes the (mock) position: it records
///         the execution price and both timestamps so the end-to-end latency
///         of the origin-event -> reactive-tx -> callback loop is measurable
///         on-chain.
/// @dev Funded in Base Sepolia ETH at deployment; callbacks are billed to
///      this contract by the proxy.
contract StopLossExecutor is AbstractCallback {
    /// @notice Emitted when a stop-loss callback lands.
    /// @param reactive The reactive contract that requested the callback
    ///        (injected by the proxy into the first argument slot).
    /// @param price Price that crossed the threshold (1e8 scale).
    /// @param originTimestamp Origin-chain block timestamp of the price event.
    /// @param executedAt This chain's block timestamp when the callback ran.
    ///        `executedAt - originTimestamp` is the full-loop latency.
    event StopLossExecuted(address indexed reactive, uint256 price, uint256 originTimestamp, uint256 executedAt);

    bool public executed;
    uint256 public executionCount;
    uint256 public executedPrice;
    uint256 public lastOriginTimestamp;
    uint256 public lastExecutedAt;

    /// @param callbackProxy_ Base Sepolia callback proxy
    ///        (0x476F44b11F5C942c58f4c8E3d0300E5710743585).
    /// @param callbackSender_ The StopLossReactive address on Lasna. Immutable:
    ///        deploy the reactive contract first.
    constructor(IPayable callbackProxy_, address callbackSender_)
        payable
        AbstractCallback(callbackProxy_, callbackSender_)
    {}

    /// @notice Callback entry point. Guarded twice: only the callback proxy
    ///         may call it, and only for callbacks requested by our reactive
    ///         contract.
    function executeStopLoss(address reactive_, uint256 price_, uint256 originTimestamp_)
        external
        onlyServiceProvider
        onlyCallbackSender(reactive_)
    {
        executed = true;
        executionCount++;
        executedPrice = price_;
        lastOriginTimestamp = originTimestamp_;
        lastExecutedAt = block.timestamp;
        emit StopLossExecuted(reactive_, price_, originTimestamp_, block.timestamp);
    }

    /// @notice Full-loop latency of the last execution, in seconds
    ///         (callback timestamp minus origin-event timestamp).
    function lastLatency() external view returns (uint256) {
        if (lastExecutedAt == 0) return 0;
        return lastExecutedAt - lastOriginTimestamp;
    }

    /// @notice Settles outstanding callback debt from this contract's own
    ///         balance. Open to any caller.
    function coverDebt() external {
        _coverDebt();
    }
}
