# 1 — Unstoppable

> **Difficulty:** 🟢 Easy · **Category:** ERC4626 / accounting · **Status:** ✅ Solved

## Conditions of the CTF challenge

>There's a tokenized vault with a million DVT tokens deposited. It’s offering flash loans for free, until the grace period ends.
>To catch any bugs before going 100% permissionless, the developers decided to run a live beta in testnet. There's a monitoring contract to check liveness of the flashloan feature.
>Starting with 10 DVT tokens in balance, show that it's possible to halt the vault. It must stop offering flash loans.

## TL;DR

Directly transferring DVT tokens to the [UnstoppableVault](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableVault.sol#L16-L134) contract (assuming the player holds 10 DVT) causes an accounting desynchronization, as [UnstoppableVault](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableVault.sol#L16-L134) expects all transfers to be handled exclusively via the [deposit()](https://github.com/transmissions11/solmate/blob/97bdb2003b70382996a79a406813f76417b1cf90/src/tokens/ERC4626.sol#L46-L59) function.
Within the [flashLoan()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableVault.sol#L78-L104) function, [UnstoppableVault](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableVault.sol#L16-L134) verifies that its DVT (asset) balance matches its tDVT (share) balance. By increasing the DVT balance without a corresponding increase in the tDVT balance, this condition is violated. Consequently, any call to [flashLoan()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableVault.sol#L78-L104)—including those initiated by [UnstoppableMonitor](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableMonitor.sol#L12-L54) — will revert with an [InvalidBalance()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableVault.sol#L28) error.
This effectively blocks the [flashLoan()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableVault.sol#L78-L104) function, which is the objective of the challenge.

## Vulnerability Root cause

[flashLoan()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableVault.sol#L78-L104) assumes a constant 1:1 ratio between DVT (assets) and tDVT (shares).

[flashLoan()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableVault.sol#L78-L104) uses a check:
```solidity
uint256 balanceBefore = totalAssets();
if (convertToShares(totalSupply) != balanceBefore) revert InvalidBalance();
```
In turn, [convertToShares()](https://github.com/transmissions11/solmate/blob/97bdb2003b70382996a79a406813f76417b1cf90/src/tokens/ERC4626.sol#L12-L544-L129) uses a check:
```solidity
    uint256 supply = totalSupply;
    return supply == 0 ? assets : assets.mulDivDown(supply, totalAssets());
```

[mulDivDown()](https://github.com/transmissions11/solmate/blob/97bdb2003b70382996a79a406813f76417b1cf90/src/utils/FixedPointMathLib.sol#L36-L52) takes the arguments x = totalSupply(), y = totalSupply(), and denominator = totalAssets(), and performs a calculation that can be schematically represented as:
$\displaystyle \frac{tDVT^2}{DVT}$

This then turns into a check that can be written as:
$\displaystyle \frac{tDVT^2}{DVT} == DVT$
Which simplifies to:
$\displaystyle tDVT^2 == DVT^2$
$\displaystyle tDVT == DVT$

In other words, the check effectively requires a 1:1 ratio to take out a flash loan.
This condition can be easily violated by performing a direct transfer that bypasses the deposit function.

## Attack

1. Player sends their entire DVT balance directly to the vault (bypassing [deposit()](https://github.com/transmissions11/solmate/blob/97bdb2003b70382996a79a406813f76417b1cf90/src/tokens/ERC4626.sol#L46-L59)) using [token.transfer()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/test/Unstoppable.t.sol#L115).
2. `totalAssets()` increases, `totalSupply()` stays the same.
3. Any [flashLoan()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableVault.sol#L78-L104) call now reverts with [InvalidBalance()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableVault.sol#L28).
4. [UnstoppableMonitor](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/src/UnstoppableMonitor.sol#L12-L54) catches the revert and pauses the vault.
5. [checkSolvedByPlayer](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/9ae9cefffa92560b3aaefd96166eaaf3b20139ac/1-unstoppable/test/Unstoppable.t.sol#L100) passes.

## Mitigation

If maintaining a 1:1 ratio between the asset and the shares is critical, this vulnerability can be addressed by tracking the vault's DVT balance in a separate variable, rather than relying on totalAssets() (which reads the manipulable balanceOf(this)). For example, add the following to UnstoppableVault.sol:
```solidity
uint256 recordedAssets;
```
In UnstoppableVault.sol replace
```solidity
uint256 balanceBefore = totalAssets();
if (convertToShares(totalSupply) != balanceBefore) revert InvalidBalance();

...

function afterDeposit(uint256 assets, uint256 shares) internal override nonReentrant whenNotPaused {}

...

function beforeWithdraw(uint256 assets, uint256 shares) internal override nonReentrant {}
```
with
```solidity
//uint256 balanceBefore = totalAssets(); remove
if (totalSupply != recordedAssets) revert InvalidBalance();
/*
See the "Additional" chapter for why you CAN remove convertToShares().
*/
...

function afterDeposit(uint256 assets, uint256 shares) internal override nonReentrant whenNotPaused {
    recordedAssets += assets;
}

...

function beforeWithdraw(uint256 assets, uint256 shares) internal override nonReentrant {
    recordedAssets -= assets;
    /*
    Because of this check, you will not be able to withdraw all assets from UnstoppableVault if there are unrecorded assets there.
    If you need a function that will withdraw all assets—including those that have not been recorded—it can be implemented separately.
    */
}
```

**Important! You also need to override other ERC-4626 functions to ensure that `convertToShares` and `convertToAssets` behave correctly. The fixes provided above are an explanation of the basis of the fix and not the full vulnerability fix code!**
*Note: overriding convertToShares/convertToAssets to use recordedAssets is a design decision, not a strict ERC-4626 violation — the spec constrains the result (average-user's price-per-share), not the internal variables. However, it creates a divergence from totalAssets() that integrators reading the raw values should be aware of. The alternative — replacing the ratio check with a per-call invariant — avoids this divergence entirely.*

## Additional

In Damn Vulnerable DeFi, Unstoppable, there is an [incorrect comment](https://github.com/theredguild/damn-vulnerable-defi/blob/64fddf9f96de2782f8868898d68673acb295119c/src/unstoppable/UnstoppableVault.sol#L85)
There’s a line there:
```solidity
    if (convertToShares(totalSupply) != balanceBefore) revert InvalidBalance(); // enforce ERC4626 requirement
```

The code comment claims the check "enforces ERC4626 requirement".
This is incorrect, for several reasons.
**First**, the ERC4626 specification does not describe a mechanism for flash loans, nor does it recommend or mandate any checks related to them.
**Second**, as previously noted, the mathematical comparisons are entirely equivalent.
**Third**, the ERC4626 specification cannot, by definition, require a fixed ratio between assets and shares; the very purpose of the "shares" concept—and the reason ERC4626 was created—is precisely to allow for a variable ratio between assets and the shares representing them.
**Fourth**, the comment claims the check "enforces ERC4626 requirement". ERC-4626 says nothing about flash loans, and — contrary to what the comment implies — it imposes no fixed assets/shares ratio. Its requirements on the conversion functions are about their behaviour, not about a ratio:
`convertToShares`/`convertToAssets` MUST NOT include fees, MUST NOT vary depending on the caller, MUST NOT reflect slippage or other on-chain conditions, MUST round down, and MUST NOT revert except on overflow. The closest thing to a manipulability statement in the spec is the note that `preview*` methods are manipulable by altering on-chain conditions and are therefore not always safe as price oracles — which is a warning about usage, not a mandate to guard against direct transfers. The check in [flashLoan()](...) does not enforce any of this: it is the check itself that breaks on a direct transfer, i.e. it makes `flashLoan()` a victim of share-price manipulation instead of defending the conversion functions from it. This is a **vulnerability created for the purpose of completing the challenge, and that’s fine**. But it is **NOT an ERC requirement**.

HOWEVER, establishing a 1:1 ratio and verifying it is **NOT** an error in itself. The error lies in labeling this as *"enforcing an ERC4626 requirement."*


Furthermore, there is an issue with how `convertToShares()` is being called. Importantly, this is **NOT** a violation of the ERC4626 specification in general and convertToShares in particular. Rather, it is a semantic error. The name `convertToShares()` implies "converts a given value into shares." Given that ERC4626 defines the relationship between shares and assets, it is logical to assume that `convertToShares()` expects an asset amount as input, not a share amount. Therefore, passing `totalSupply` into this function is semantically incorrect.


## References

- [Damn Vulnerable DeFi — Unstoppable](https://www.damnvulnerabledefi.xyz/challenges/unstoppable/)
- [ERC-4626: Tokenized Vaults](https://eips.ethereum.org/EIPS/eip-4626)
- [OpenZeppelin ERC4626 implementation](https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/contracts/token/ERC20/extensions/ERC4626.sol)