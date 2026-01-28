// SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;

import {Test, console} from "forge-std/Test.sol";
import {FundMe} from "../../src/FundMe.sol";
import {DeployFundMe} from "../../script/DeployFundMe.s.sol";

contract FundMeTest is Test {
  FundMe fundMe;

  address USER = makeAddr("user");
  uint256 constant SEND_VALUE = 0.1 ether;
  uint256 constant STARTING_BALANCE = 10 ether;
  uint256 constant GAS_PRICE = 1;

  function setUp() external {
    DeployFundMe deployFundMe = new DeployFundMe();
    fundMe = deployFundMe.run();
    vm.deal(USER, STARTING_BALANCE);
  }

  function testMinimumDollarIsFive() public view {
    assertEq(fundMe.MINIMUM_USD(), 5e18);
  }

  function testOwnerIsMsgSender() public view {
    assertEq(fundMe.getOwner(), msg.sender);
  }

  function testPriceFeedVersionIsAccurate() public view {
    uint256 version = fundMe.getVersion();
    assertEq(version, 4);
  }

  function testFundFailsWithoutEnoughETH() public {
    vm.expectRevert(); // hey this next line should revert
    // assert this tx fails/reverts
    fundMe.fund(); // with no value sent, should revert and the test will pass bcause we expected it to revert
  }

  function testFundUpdatesFundedDataStructure() public {
    vm.prank(USER);

    //vm.prank(address(1)); // next tx will be sent by address(1)
    fundMe.fund{value: SEND_VALUE}(); // send 1 ETH

    uint256 amountFunded = fundMe.getAddressToAmountFunded(USER);
    assertEq(amountFunded, SEND_VALUE);
  }

  function testAddsFunderToArrayOfFunders() public {
    vm.prank(USER);
    fundMe.fund{value: SEND_VALUE}();

    address funder = fundMe.getFunder(0);
    assertEq(funder, USER);
  }

  modifier funded() {
    vm.prank(USER);
    fundMe.fund{value: SEND_VALUE}();
    _;
  }

  function testOnlyOwnerCanWithdraw() public funded {
    vm.prank(USER);
    //fundMe.fund{value: SEND_VALUE}();

    vm.expectRevert(); // skips next transaction thats not a vm cheatcode
    //vm.prank(USER); // could switch the order of these two lines if i wanted to

    fundMe.withdraw(); // expect this to revert because msg.sender != owner
  }

  /** why prank twice?
   *
   * vm.prank(address) tells Foundry:

    “For the next external call only, set msg.sender to this address.”

    After that call finishes, Foundry resets msg.sender back to the default (the test contract)

    vm.prank(USER);
    fundMe.fund{value: SEND_VALUE}();
    msg.sender = USER

    USER successfully funds the contract

    prank is now consumed
   */

  function testWithDrawWithASingleFunder() public funded {
    // arrange
    uint256 startingOwnerBalance = fundMe.getOwner().balance;
    uint256 startingFundMeBalance = address(fundMe).balance;

    // act
    uint256 gasStart = gasleft(); // 1000  This is remaining gas right before withdraw(), Think: “how much gas do I have left in the tank before the call?”, It is not “gas used so far”
    vm.txGasPrice(GAS_PRICE);
    vm.prank(fundMe.getOwner()); // 200      make sure we're the owner bc only owner can withdraw
    fundMe.withdraw(); // Gas gets burned here

    uint256 gasEnd = gasleft(); // 800 // This is remaining gas right after withdraw()
    uint256 gasUsed = (gasStart - gasEnd) * tx.gasprice;
                      // (gasStart - gasEnd) = gas units consumed by withdraw()
    console.log("Gas used:", gasUsed);
    // assert
    uint256 endingOwnerBalance = fundMe.getOwner().balance;
    uint256 endingFundMeBalance = address(fundMe).balance;
    assertEq(endingFundMeBalance, 0);
    assertEq(
      startingFundMeBalance + startingOwnerBalance,
      endingOwnerBalance
    );
  }

  /** 👉 It’s the remaining gas in the current call frame at that exact line of execution.

What that actually means in Foundry

When your test runs, Foundry executes it like a normal EVM transaction:

EOA → TestContract.testWithDrawWithASingleFunder()


So there is already a transaction in progress:

gas was allocated to the test call

some gas has already been spent:

function entry

modifiers (funded)

storage reads

balance reads

cheatcodes

etc

Now when you do:

uint256 gasStart = gasleft();


This means:

“How much gas is still available inside this transaction at this exact line.”

So yes — it is:

✅ remaining gas right before withdraw()
inside the same transaction context.
   *
   */

  function testWithdraFromMultipleFunders() public funded {
    // arrange
    uint160 numberOfFunders = 10;
    uint160 startingFunderIndex = 1;

    for (uint160 i = startingFunderIndex; i < numberOfFunders; i++) {
      // vm.prank(address(i)); // could do it this way too
      hoax(address(i), SEND_VALUE); // hoax does both prank and deal in one line
      fundMe.fund{value: SEND_VALUE}();
    }

    uint256 startingOwnerBalance = fundMe.getOwner().balance;
    uint256 startingFundMeBalance = address(fundMe).balance;

    // act, withdraw function
    vm.startPrank(fundMe.getOwner());
    fundMe.withdraw();
    vm.stopPrank();

    // assert
    assert(address(fundMe).balance == 0);
    assert(
      startingFundMeBalance + startingOwnerBalance ==
        fundMe.getOwner().balance
    );
  }

  function testWithdraFromMultipleFundersCheaper() public funded {
    // arrange
    uint160 numberOfFunders = 10;
    uint160 startingFunderIndex = 1;

    for (uint160 i = startingFunderIndex; i < numberOfFunders; i++) {
      // vm.prank(address(i)); // could do it this way too
      hoax(address(i), SEND_VALUE); // hoax does both prank and deal in one line
      fundMe.fund{value: SEND_VALUE}();
    }

    uint256 startingOwnerBalance = fundMe.getOwner().balance;
    uint256 startingFundMeBalance = address(fundMe).balance;

    // act, withdraw function
    vm.startPrank(fundMe.getOwner());
    fundMe.cheaperWithdraw();
    vm.stopPrank();

    // assert
    assert(address(fundMe).balance == 0);
    assert(
      startingFundMeBalance + startingOwnerBalance ==
        fundMe.getOwner().balance
    );
  }

}
