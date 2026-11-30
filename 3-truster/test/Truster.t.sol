// SPDX-License-Identifier: MIT
// Damn Vulnerable DeFi v4 (https://damnvulnerabledefi.xyz)
pragma solidity =0.8.25;

import {Test, console} from "forge-std/Test.sol";
import {DamnValuableToken} from "damn-vulnerable-defi-contracts/DamnValuableToken.sol";
import {TrusterLenderPool} from "../src/TrusterLenderPool.sol";
import {TrusterAttacker} from "./TrusterAttacker.sol";

contract TrusterChallenge is Test {
    address deployer = makeAddr("deployer");
    address player = makeAddr("player");
    address recovery = makeAddr("recovery");
    
    uint256 constant TOKENS_IN_POOL = 1_000_000e18;

    DamnValuableToken public token;
    TrusterLenderPool public pool;

    modifier checkSolvedByPlayer() {
        vm.startPrank(player, player);
        _;
        vm.stopPrank();
        _isSolved();
    }

    /**
     * SETS UP CHALLENGE - DO NOT TOUCH
     */
    function setUp() public {
        startHoax(deployer);
        // Deploy token
        token = new DamnValuableToken();

        // Deploy pool and fund it
        pool = new TrusterLenderPool(token);
        token.transfer(address(pool), TOKENS_IN_POOL);

        vm.stopPrank();
    }

    /**
     * VALIDATES INITIAL CONDITIONS - DO NOT TOUCH
     */
    function test_assertInitialState() public view {
        assertEq(address(pool.token()), address(token));
        assertEq(token.balanceOf(address(pool)), TOKENS_IN_POOL);
        assertEq(token.balanceOf(player), 0);
    }

    /**
     * CODE YOUR SOLUTION HERE
     */

    /// @dev
    /// Exploit: The pool allows the caller to execute a call to any
    /// target on behalf of the pool itself. This makes it possible to
    /// interact with the token for which the pool issues flash loans,
    /// and to authorize any party to transfer any amount of tokens to
    /// any other address.
    /// Attack is executed in the constructor to satisfy the challenge's
    /// single-transaction constraint: the player's nonce must remain 1,
    /// so the entire exploit (flashLoan + approve spoofing + transferFrom)
    /// must happen within a single CREATE from the player.
    
    function test_truster() public checkSolvedByPlayer {
        // === Phase 1: sanity ===
        // The pool must start with one million tokens.
        // The player must start with zero tokens.
        // The recovery must start with zero tokens.
        // Otherwise there is violation of
        // the initial conditions of the task

        console.log("Pool DVT balance:", token.balanceOf(address(pool)));
        console.log("Player DVT balance:", token.balanceOf(player));
        console.log("Recovery DVT balance:", token.balanceOf(recovery));
        assertEq(token.balanceOf(address(pool)), TOKENS_IN_POOL, "Pool should hold a million tokens before the attack");
        assertEq(token.balanceOf(player), 0, "Player should have no tokens before attacking");
        assertEq(token.balanceOf(recovery), 0, "Recovery should have no tokens before attacking");

        // === Phase 2: attack ===
        // Step 1: The player creates their own smart contract
        // that implements the attack within its constructor.
        // For the subsequent steps of the attack, see TrusterExploit.sol.
        console.log("Deploying TrusterAttacker and executing attack...");
        new TrusterAttacker(pool, token, recovery, TOKENS_IN_POOL);

        // === Phase 3: assertion ===
        // The player never holds tokens: TrusterAttacker moves
        // them directly from the pool to the recovery account.
        // The pool has no tokens, and the
        // recovery address holds 1 million tokens (exactly the amount
        // that was in the pool before the attack).
        // Otherwise, the assertion is false, meaning the attack did not
        // go as planned or failed.

        console.log("Pool DVT balance:", token.balanceOf(address(pool)));
        console.log("Player DVT balance:", token.balanceOf(player));
        console.log("Recovery DVT balance:", token.balanceOf(recovery));
        console.log("Player nonce after attack:", vm.getNonce(player));
        assertEq(token.balanceOf(address(pool)), 0, "Pool should have no tokens after attacking");
        assertEq(token.balanceOf(player), 0, "Player should have no tokens after attacking");
        assertEq(token.balanceOf(recovery), TOKENS_IN_POOL, "Recovery should hold a million tokens after the attack");
        assertEq(vm.getNonce(player), 1, "Player should execute exactly one tx");
    }

    /**
     * CHECKS SUCCESS CONDITIONS - DO NOT TOUCH
     */
    function _isSolved() private view {
        // Player must have executed a single transaction
        assertEq(vm.getNonce(player), 1, "Player executed more than one tx");

        // All rescued funds sent to recovery account
        assertEq(token.balanceOf(address(pool)), 0, "Pool still has tokens");
        assertEq(token.balanceOf(recovery), TOKENS_IN_POOL, "Not enough tokens in recovery account");
    }
}
