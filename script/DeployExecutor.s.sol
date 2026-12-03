// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Script} from "forge-std/Script.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {StopLossExecutor} from "../src/StopLossExecutor.sol";

/// @notice Step 3 (Base Sepolia): deploy the callback executor, funded with
///         Base Sepolia ETH so callbacks can be billed. Then call
///         `setExecutor` on the reactive contract (step 4).
/// Env: REACTIVE (StopLossReactive address on Lasna), FUND_ETH (wei, optional).
/// Run:
///   REACTIVE=0x... forge script script/DeployExecutor.s.sol --rpc-url base_sepolia --broadcast --private-key $PRIVATE_KEY
contract DeployExecutor is Script {
    /// @notice Base Sepolia callback proxy (Reactive docs, Origins & Destinations).
    address internal constant BASE_SEPOLIA_CALLBACK_PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;

    function run() external {
        address reactive = vm.envAddress("REACTIVE");
        uint256 fund = vm.envOr("FUND_ETH", uint256(0.01 ether));

        vm.startBroadcast();
        new StopLossExecutor{value: fund}(IPayable(payable(BASE_SEPOLIA_CALLBACK_PROXY)), reactive);
        vm.stopBroadcast();
    }
}
