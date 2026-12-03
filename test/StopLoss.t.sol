// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Test} from "forge-std/Test.sol";
import {ISystemContract} from "@reactive/src/interfaces/ISystemContract.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {IReactive} from "@reactive/src/interfaces/IReactive.sol";
import {StopLossReactive} from "../src/StopLossReactive.sol";
import {StopLossExecutor} from "../src/StopLossExecutor.sol";
import {MockPriceOracle} from "../src/MockPriceOracle.sol";

/// @notice Minimal stand-in for the Reactive system contract, etched at the
///         canonical address so AbstractReactive talks to it in tests.
contract MockSystemContract {
    struct Sub {
        uint256 chainId;
        address contract_;
        uint256 topic0;
    }

    Sub[] public subs;
    ISystemContract.CallbackConfiguration_V_1_0 public lastCallback;
    uint256 public callbackCount;

    function subscribe(uint256 chainId_, address contract_, uint256 topic0_, uint256, uint256, uint256) external {
        subs.push(Sub(chainId_, contract_, topic0_));
    }

    function unsubscribe(uint256, address, uint256, uint256, uint256, uint256) external {}

    function requestCallbackV_1_0(ISystemContract.CallbackConfiguration_V_1_0 memory config_) external {
        lastCallback = config_;
        callbackCount++;
    }

    function requestCallback(ISystemContract.CallbackVersion, bytes memory) external {}

    // IPayable surface used by AbstractPayer.
    function depositTo(address) external payable {}
    function withdrawFrom(address, uint256) external {}
    function reserves(address) external pure returns (uint256) {
        return 0;
    }
    function debt(address) external pure returns (uint256) {
        return 0;
    }
    function getPayer(address) external pure returns (address) {
        return address(0);
    }
    receive() external payable {}
}

contract StopLossTest is Test {
    address internal constant SYSTEM_ADDR = 0x8888888888888888888888888888888888888888;
    uint256 internal constant BASE_SEPOLIA = 84532;
    uint256 internal constant PRICE_TOPIC0 = uint256(keccak256("PriceUpdated(uint256,uint256)"));

    MockSystemContract internal systemMock;
    MockPriceOracle internal oracle;
    StopLossReactive internal reactive;
    StopLossExecutor internal executor;

    address payable internal proxy = payable(address(0xBEEF));

    function setUp() public {
        systemMock = new MockSystemContract();
        vm.etch(SYSTEM_ADDR, address(systemMock).code);
        systemMock = MockSystemContract(payable(SYSTEM_ADDR));

        oracle = new MockPriceOracle(100_00000000); // $100.00
        reactive = new StopLossReactive{value: 1 ether}(
            BASE_SEPOLIA, address(oracle), PRICE_TOPIC0, BASE_SEPOLIA, 90_00000000 // threshold $90.00
        );
        executor = new StopLossExecutor{value: 1 ether}(IPayable(proxy), address(reactive));
        reactive.setExecutor(address(executor));
    }

    function _log(uint256 price, uint256 ts) internal view returns (IReactive.LogRecord memory) {
        return IReactive.LogRecord({
            chainId: BASE_SEPOLIA,
            contractAddress: address(oracle),
            topic0: PRICE_TOPIC0,
            topic1: 0,
            topic2: 0,
            topic3: 0,
            data: abi.encode(price, ts),
            blockNumber: 1,
            opCode: 1,
            blockHash: 0,
            txHash: 0,
            logIndex: 0
        });
    }

    function test_subscribesOnDeploy() public view {
        (uint256 chainId, address c, uint256 t0) = systemMock.subs(0);
        assertEq(chainId, BASE_SEPOLIA);
        assertEq(c, address(oracle));
        assertEq(t0, PRICE_TOPIC0);
    }

    function test_noTriggerAboveThreshold() public {
        vm.prank(SYSTEM_ADDR);
        reactive.react(_log(95_00000000, 1000));
        assertEq(systemMock.callbackCount(), 0);
        assertFalse(reactive.triggered());
    }

    function test_triggersAtOrBelowThreshold() public {
        vm.prank(SYSTEM_ADDR);
        reactive.react(_log(89_00000000, 1000));
        assertEq(systemMock.callbackCount(), 1);
        assertTrue(reactive.triggered());
        assertEq(reactive.lastTriggerPrice(), 89_00000000);

        (uint256 chainId, address recipient, uint64 gasLimit, bytes memory payload) = systemMock.lastCallback();
        assertEq(chainId, BASE_SEPOLIA);
        assertEq(recipient, address(executor));
        assertGe(gasLimit, 100_000);
        // Payload: selector + address(0) placeholder + price + origin ts.
        bytes memory expected =
            abi.encodeWithSignature("executeStopLoss(address,uint256,uint256)", address(0), 89_00000000, 1000);
        assertEq(payload, expected);
    }

    function test_latchPreventsDoubleFireUntilReset() public {
        vm.prank(SYSTEM_ADDR);
        reactive.react(_log(80_00000000, 1000));
        vm.prank(SYSTEM_ADDR);
        reactive.react(_log(70_00000000, 2000));
        assertEq(systemMock.callbackCount(), 1);

        reactive.reset();
        vm.prank(SYSTEM_ADDR);
        reactive.react(_log(70_00000000, 2000));
        assertEq(systemMock.callbackCount(), 2);
    }

    function test_reactRejectsNonSystemCaller() public {
        vm.expectRevert();
        reactive.react(_log(80_00000000, 1000));
    }

    function test_executorAcceptsAuthenticCallback() public {
        vm.prank(proxy);
        executor.executeStopLoss(address(reactive), 89_00000000, 1000);
        assertTrue(executor.executed());
        assertEq(executor.executedPrice(), 89_00000000);
        assertEq(executor.executionCount(), 1);
    }

    function test_executorRejectsWrongSender() public {
        vm.prank(proxy);
        vm.expectRevert();
        executor.executeStopLoss(address(0xDEAD), 89_00000000, 1000);
    }

    function test_executorRejectsNonProxyCaller() public {
        vm.expectRevert();
        executor.executeStopLoss(address(reactive), 89_00000000, 1000);
    }
}
