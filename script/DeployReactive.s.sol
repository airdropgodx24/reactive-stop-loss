// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Script} from "forge-std/Script.sol";
import {StopLossReactive} from "../src/StopLossReactive.sol";

/// @notice Step 2 (Reactive Lasna): deploy the reactive stop-loss, funded
///         with lREACT so reactive transactions can be billed.
/// Env: ORACLE (price source address on Base Sepolia — MockPriceOracle or
///      ChainlinkPriceAdapter), FUND_LREACT (wei, optional),
///      THRESHOLD (1e8 scale, optional, default $90.00).
/// Run:
///   ORACLE=0x... forge script script/DeployReactive.s.sol --rpc-url lasna --broadcast --private-key $PRIVATE_KEY
contract DeployReactive is Script {
    uint256 internal constant BASE_SEPOLIA = 84532;

    function run() external {
        address oracle = vm.envAddress("ORACLE");
        uint256 fund = vm.envOr("FUND_LREACT", uint256(1 ether));
        uint256 threshold = vm.envOr("THRESHOLD", uint256(90_00000000));
        uint256 topic0 = uint256(keccak256("PriceUpdated(uint256,uint256)"));

        vm.startBroadcast();
        new StopLossReactive{value: fund}(
            BASE_SEPOLIA,
            oracle,
            topic0,
            BASE_SEPOLIA,
            threshold
        );
        vm.stopBroadcast();
    }
}
