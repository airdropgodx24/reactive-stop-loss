// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Script} from "forge-std/Script.sol";
import {ChainlinkPriceAdapter} from "../src/ChainlinkPriceAdapter.sol";

/// @notice Real-feed path, step 1 (Base Sepolia): deploy the Chainlink
///         ETH/USD adapter. Feed defaults to the official Chainlink ETH/USD
///         proxy on Base Sepolia (verified on-chain: "ETH / USD", 8 decimals).
/// Env: FEED (optional override).
/// Run:
///   forge script script/DeployAdapter.s.sol --rpc-url base_sepolia --broadcast --private-key $PRIVATE_KEY
contract DeployAdapter is Script {
    address internal constant CHAINLINK_ETH_USD_BASE_SEPOLIA = 0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1;

    function run() external {
        address feed = vm.envOr("FEED", CHAINLINK_ETH_USD_BASE_SEPOLIA);
        vm.startBroadcast();
        new ChainlinkPriceAdapter(feed);
        vm.stopBroadcast();
    }
}
