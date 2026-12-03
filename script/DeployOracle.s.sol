// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Script} from "forge-std/Script.sol";
import {MockPriceOracle} from "../src/MockPriceOracle.sol";

/// @notice Step 1 (Base Sepolia): deploy the origin price oracle.
/// Run:
///   forge script script/DeployOracle.s.sol --rpc-url base_sepolia --broadcast --private-key $PRIVATE_KEY
contract DeployOracle is Script {
    function run() external {
        vm.startBroadcast();
        new MockPriceOracle(100_00000000); // $100.00 initial price
        vm.stopBroadcast();
    }
}
