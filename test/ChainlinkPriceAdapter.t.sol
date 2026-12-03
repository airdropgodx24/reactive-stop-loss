// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Test} from "forge-std/Test.sol";
import {ChainlinkPriceAdapter} from "../src/ChainlinkPriceAdapter.sol";

/// @notice Stand-in for the Chainlink aggregator proxy.
contract MockAggregator {
    int256 public answer;
    uint256 public updatedAt;
    uint80 public roundId;

    function set(int256 answer_, uint256 updatedAt_, uint80 roundId_) external {
        answer = answer_;
        updatedAt = updatedAt_;
        roundId = roundId_;
    }

    function decimals() external pure returns (uint8) {
        return 8;
    }

    function description() external pure returns (string memory) {
        return "ETH / USD";
    }

    function latestRoundData() external view returns (uint80, int256, uint256, uint256, uint80) {
        return (roundId, answer, updatedAt, updatedAt, roundId);
    }
}

contract ChainlinkPriceAdapterTest is Test {
    MockAggregator internal agg;
    ChainlinkPriceAdapter internal adapter;

    event PriceUpdated(uint256 price, uint256 timestamp);
    event RealPriceRead(uint80 roundId, uint256 price, uint256 feedUpdatedAt, uint256 pokedAt);

    function setUp() public {
        agg = new MockAggregator();
        adapter = new ChainlinkPriceAdapter(address(agg));
        vm.warp(1_800_000_000);
    }

    function test_PokeRelaysRealPrice() public {
        agg.set(152_362_935_318, 1_799_999_900, 42); // $1,523.63
        vm.expectEmit(true, true, true, true);
        emit PriceUpdated(152_362_935_318, 1_800_000_000);
        vm.expectEmit(true, true, true, true);
        emit RealPriceRead(42, 152_362_935_318, 1_799_999_900, 1_800_000_000);
        uint256 price = adapter.poke();
        assertEq(price, 152_362_935_318);
        assertEq(adapter.lastPrice(), 152_362_935_318);
        assertEq(adapter.lastFeedUpdatedAt(), 1_799_999_900);
        assertEq(adapter.lastRoundId(), 42);
        assertEq(adapter.pokeCount(), 1);
    }

    function test_PokeRevertsOnNonPositiveAnswer() public {
        agg.set(0, 1_799_999_900, 43);
        vm.expectRevert(ChainlinkPriceAdapter.InvalidAnswer.selector);
        adapter.poke();
    }

    function test_LatestPriceReadsFeed() public {
        agg.set(200_000_000_000, 1_799_999_950, 44); // $2,000.00
        (uint256 price, uint256 updatedAt) = adapter.latestPrice();
        assertEq(price, 200_000_000_000);
        assertEq(updatedAt, 1_799_999_950);
    }
}
