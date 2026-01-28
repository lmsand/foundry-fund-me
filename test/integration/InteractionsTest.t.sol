// SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;

import {Test, console} from "forge-std/Test.sol";
import {FundMe} from "../../src/FundMe.sol";
import {DeployFundMe} from "../../script/DeployFundMe.s.sol";
import {FundFundMe, WithdrawFundMe} from "../../script/Interactions.s.sol";

contract InteractionsTest is Test {
    FundMe fundMe;

    address USER = makeAddr("user");
    uint256 constant SEND_VALUE = 0.1 ether;
    uint256 constant STARTING_BALANCE = 10 ether;

    function setUp() external {
        DeployFundMe deployFundMe = new DeployFundMe();
        fundMe = deployFundMe.run();
        vm.deal(USER, STARTING_BALANCE);
    }

    function testUserCanFundAndOwnerCanWithdraw() public {
        // USER funds
        vm.prank(USER);
        fundMe.fund{value: SEND_VALUE}();

        // assert funder recorded
        address funder = fundMe.getFunder(0);
        assertEq(funder, USER);

        // OWNER withdraws
        vm.prank(fundMe.getOwner());
        fundMe.withdraw();

        // assert contract drained
        assertEq(address(fundMe).balance, 0);
    }
}
