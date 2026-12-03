// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {ISystemContract} from "@reactive/src/interfaces/ISystemContract.sol";
import {IReactive} from "@reactive/src/interfaces/IReactive.sol";
import {AbstractReactive} from "@reactive/src/base/AbstractReactive.sol";

/// @title StopLossReactive
/// @notice A "set it and forget it" stop-loss that lives on Reactive Lasna.
///         It subscribes to `PriceUpdated` events from a price oracle on Base
///         Sepolia. The moment the price crosses the user's threshold, it
///         requests a callback to the StopLossExecutor on Base Sepolia, which
///         closes the position. No bot, no keeper, no polling — the chain
///         itself watches the price.
/// @dev Deployed on Reactive Lasna (chain ID 5318007). Funded in lREACT at
///      deployment so the first reactive transaction can be billed.
contract StopLossReactive is AbstractReactive {
    /// @notice Emitted on Lasna each time the threshold is crossed and a
    ///         callback is requested. `originTimestamp` is the origin chain's
    ///         block timestamp carried in the event, so the full loop latency
    ///         (origin event -> reactive tx -> callback tx) can be measured
    ///         from explorer timestamps.
    event StopLossTriggered(uint256 price, uint256 threshold, uint256 originTimestamp, uint256 reactiveTimestamp);

    event ThresholdUpdated(uint256 threshold);
    event ExecutorUpdated(address executor);

    uint64 private constant CALLBACK_GAS_LIMIT = 1_000_000;

    address public immutable owner;

    uint256 public immutable originChainId;
    address public immutable originContract;
    uint256 public immutable topic0;

    /// @notice Destination chain for the callback (Base Sepolia).
    uint256 public immutable destinationChainId;

    /// @notice Stop-loss threshold (same scale as the oracle price, 1e8).
    uint256 public threshold;

    /// @notice Callback recipient on the destination chain. Set after the
    ///         executor is deployed (it needs this contract's address first).
    address public executor;

    /// @notice Latch so one crossing fires exactly one callback. The owner
    ///         can re-arm with `reset()`.
    bool public triggered;

    uint256 public triggerCount;
    uint256 public lastTriggerPrice;
    uint256 public lastOriginTimestamp;
    uint256 public lastReactiveTimestamp;

    error NotOwner();
    error ExecutorNotSet();

    /// @param originChainId_ Chain hosting the price oracle (Base Sepolia: 84532).
    /// @param originContract_ The MockPriceOracle address on the origin chain.
    /// @param topic0_ keccak256("PriceUpdated(uint256,uint256)").
    /// @param destinationChainId_ Chain hosting the executor (Base Sepolia: 84532).
    /// @param threshold_ Initial stop-loss threshold (1e8 scale).
    constructor(
        uint256 originChainId_,
        address originContract_,
        uint256 topic0_,
        uint256 destinationChainId_,
        uint256 threshold_
    ) payable {
        owner = msg.sender;
        originChainId = originChainId_;
        originContract = originContract_;
        topic0 = topic0_;
        destinationChainId = destinationChainId_;
        threshold = threshold_;

        SYSTEM.subscribe(
            originChainId_,
            originContract_,
            topic0_,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    /// @inheritdoc IReactive
    function react(LogRecord memory log_) external onlySystem {
        // Only our oracle's PriceUpdated (LOG1: topic0 only, values in data).
        if (log_.chainId != originChainId || log_.contractAddress != originContract || log_.topic0 != topic0) {
            return;
        }
        if (triggered || executor == address(0)) return;

        (uint256 price, uint256 originTimestamp) = abi.decode(log_.data, (uint256, uint256));
        if (price > threshold) return;

        triggered = true;
        triggerCount++;
        lastTriggerPrice = price;
        lastOriginTimestamp = originTimestamp;
        lastReactiveTimestamp = block.timestamp;

        emit StopLossTriggered(price, threshold, originTimestamp, block.timestamp);

        // First payload argument is the reserved sender slot: pass address(0);
        // Reactive Network overwrites it with this contract's address.
        bytes memory payload = abi.encodeWithSignature(
            "executeStopLoss(address,uint256,uint256)",
            address(0),
            price,
            originTimestamp
        );

        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: destinationChainId,
                recipient: executor,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: payload
            })
        );
    }

    /// @notice Point the callback at the deployed executor (owner only).
    function setExecutor(address executor_) external {
        if (msg.sender != owner) revert NotOwner();
        executor = executor_;
        emit ExecutorUpdated(executor_);
    }

    /// @notice Move the stop-loss level (owner only).
    function setThreshold(uint256 threshold_) external {
        if (msg.sender != owner) revert NotOwner();
        threshold = threshold_;
        emit ThresholdUpdated(threshold_);
    }

    /// @notice Re-arm after a trigger (owner only).
    function reset() external {
        if (msg.sender != owner) revert NotOwner();
        triggered = false;
    }

    /// @notice Settles outstanding reactive-transaction debt from this
    ///         contract's own balance. Open to any caller so a third party
    ///         can restart a stalled contract by funding it.
    function coverDebt() external {
        _coverDebt();
    }
}
