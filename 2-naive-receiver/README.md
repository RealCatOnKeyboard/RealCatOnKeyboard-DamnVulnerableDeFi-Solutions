# 2 — Naive receiver

> **Difficulty:** 🟢 Easy · **Category:** multicalls / flash loans · **Status:** ✅ Solved

## Conditions of the CTF challenge

>There’s a pool with 1000 WETH in balance offering flash loans. It has a fixed fee of 1 WETH. The pool supports meta-transactions by integrating with a permissionless forwarder contract.
>A user deployed a sample contract with 10 WETH in balance. Looks like it can execute flash loans of WETH.
>All funds are at risk! Rescue all WETH from the user and the pool, and deposit it into the designated recovery account.

## TL;DR

This challenge requires chaining two vulnerabilities.
Vuln A: The first vulnerability stems from [FlashLoanReceiver](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/FlashLoanReceiver.sol#L8-L44) failing to verify that the flash-loan initiator is trusted. Because [onFlashLoan()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/FlashLoanReceiver.sol#L15-L25) blindly approves the pool for amount + fee, anyone can initiate a loan on the receiver's behalf, forcing it to pay the fixed 1 WETH fee out of its own balance. Ten zero-amount loans drain its 10 WETH (1 WETH fixed fee × 10 calls). 
Vuln B: The second vulnerability arises from the [NaiveReceiverPool](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L11-L93) placing blind trust in the [BasicForwarder](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/BasicForwarder.sol#L13-L104). The [BasicForwarder](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/BasicForwarder.sol#L13-L104) is a permissionless relay: it executes any validly signed request, and the caller need not be the from address. In this attack the player signs their own request (from = player) and submits it — a legitimate use of the relay. The vulnerability lies not in the forwarder but in how [NaiveReceiverPool](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L11-L93) trusts it: the pool implements multicall(), and inside it the [_msgSender()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L86-L92) flaw becomes exploitable — because multicall uses delegatecall, msg.sender stays equal to the forwarder while per-call calldata is attacker-controlled, so [_msgSender()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L86-L92) returns whatever 20 bytes the attacker appends (here feeReceiver).



## Vulnerability Root cause

The two vulnerabilities are of a different nature.

The first vulnerability stems primarily from:
```solidity
// Return funds to pool
WETH(payable(token)).approve(pool, amountToBeRepaid);
```

The concept of an automatic `IERC20(token).approve()` call when taking out a flash loan is not, in itself, an inherent vulnerability. The issue arises when a smart contract implementing such a function fails to verify the identity of the entity that actually initiated the flash loan. In this design the receiver is a separate address from the initiator; the receiver therefore must not blindly trust anyone who initiates a loan on its behalf. [FlashLoanReceiver](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/FlashLoanReceiver.sol#L8-L44) blindly approves repayment for any initiator. If the caller and the recipient are different addresses and the fee is intended to be charged to the recipient, the recipient should either explicitly designate the caller as a trusted address or avoid implementing automatic `IERC20(token).approve()` calls to the pool upon receiving funds (even when the amount received is zero). Even changing the fee model to a flexible (e.g., proportional) one would not resolve this problem. Within [onFlashLoan()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/FlashLoanReceiver.sol#L15-L25) the receiver computes amountToBeRepaid = amount + fee and blindly approves the pool for that amount — whatever the fee is.

With a fixed fee of 1 WETH, just ten zero-amount flash loans are enough to completely drain the recipient’s funds. It is worth noting that a fixed fee is not strictly necessary to carry out this attack: even if the fee were proportional to the loan amount, an attacker could select a loan amount that would result in a fee large enough to deplete the victim's available funds. The core of the problem is that the recipient is forced to pay fees for loans they did not initiate themselves.
*In the end, the fixed fee is NOT the cause of the vulnerability, but it makes the attack easier to implement.*

The second vulnerability stems from the assumption that [BasicForwarder](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/BasicForwarder.sol#L13-L104) itself implements the necessary security checks. Granting special privileges to another smart contract is not, in and of itself, a vulnerability: [BasicForwarder](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/BasicForwarder.sol#L13-L104) correctly implements the relay pattern (signature verification by from). The problem is that [NaiveReceiverPool](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L11-L93) relies on the forwarder to enforce a security boundary it does not actually control. In the original ERC-2771 design the forwarder appends the real sender to the user's call — but multicall performs a delegatecall, which preserves msg.sender = forwarder while letting the attacker supply arbitrary per-call calldata (calls[i]). [NaiveReceiverPool](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L11-L93) should be responsible for enforcing security checks, rather than relying on [BasicForwarder](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/BasicForwarder.sol#L13-L104) to do so. The specific way in which the design of [_msgSender()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L86-L92) trusts calldata, which becomes attacker-controlled once combined with multicall's delegatecall semantics — has already been described in the TL;DR section.

## Attack

1. The player constructs an array of calls consisting of ten zero-amount flash loans directed to the victim's address.
2. The player appends a withdraw(WETH_IN_POOL + WETH_IN_RECEIVER, recovery) call (i.e. 1010 WETH — the deployer's original 1000 WETH deposit plus 10 × 1 WETH in accumulated fees) and appends the feeReceiver address at the end, ensuring that the final 20 bytes of the data correspond to the `feeReceiver` address.
3. The player creates a [BasicForwarder.Request](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/BasicForwarder.sol#L14-L22) structure, specifying their own details, an adequate amount of gas, a sufficiently distant deadline, and incorporating the previously constructed array of calls.
4. The player generates a hash of this [Request](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/BasicForwarder.sol#L14-L22) (in accordance with EIP-712) and signs it with their private key to obtain a signature.
5. The player invokes [execute()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/BasicForwarder.sol#L55-L74), triggering the automatic execution of the sequence of internal calls.
6. [checkSolvedByPlayer](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/test/NaiveReceiver.t.sol#L88) passes.

## Mitigation

There are two vulnerabilities, and they must be addressed separately.

The first vulnerability can be mitigated in several ways; the simplest approach is to avoid using automatic `IERC20(token).approve()` calls, or to ensure that the transaction fee is paid by the caller rather than the recipient. But if it's critical to leave these features, then one option is to add to [FlashLoanReceiver](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/FlashLoanReceiver.sol#L8-L44) the ability to add trusted addresses that can call a flash loan to the [FlashLoanReceiver](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/FlashLoanReceiver.sol#L8-L44) address without verification (we assume that trusted addresses are bona fide and will not exploit the vulnerability).

was:
```solidity
constructor(address _pool) {
    pool = _pool;
}

...
// The first parameter (initiator) is deliberately
// unnamed — the receiver never inspects it, which
// is the root cause
function onFlashLoan(address, address token, uint256 amount, uint256 fee, bytes calldata) external returns (bytes32) {...}

```

became:
```solidity
mapping(address => bool) private trustedInitiators;
address private owner;

//Add an owner (the deployer) and a trusted-initiator registry
//Here owner is the receiver's trusted user 
//(the account that deployed it), not the pool's feeReceiver.
constructor(address _pool, address _owner) {
    pool = _pool;
    owner = _owner;
}

modifier onlyOwner() {
    require(msg.sender == owner, "Not owner");
    _;
}

modifier checkInitiator(address initiator) {
    /*
    Note: the owner (the deployer) is always trusted and bypasses the trustedInitiators mapping — the mapping only governs additional addresses.
    */
    if initiator != owner {
        require(trustedInitiators[initiator], "The initiator must be trusted");
    }
    _;
}

function addTrustedInitiator(address newInitiator) public onlyOwner {
    trustedInitiators[newInitiator] = true;
}

function removeTrustedInitiator(address initiator) public onlyOwner {
    delete trustedInitiators[initiator];
}
...

function onFlashLoan(address initiator, address token, uint256 amount, uint256 fee, bytes calldata) external checkInitiator(initiator) returns (bytes32) {...}

```

The second vulnerability requires either removing the [_msgSender()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L86-L92) function from the pool or ceasing its use within the [withdraw()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L66-L73) function; otherwise, this combination allows any party to impersonate any other entity, regardless of whether the forwarder itself is correctly implemented or "trusted". Even if such functionality were implemented securely, it fundamentally contradicts the core principles of DeFi: a pool should not have the capability to impersonate its users and unilaterally withdraw their funds.

Note: deposit() also relies on [_msgSender()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L86-L92); the same spoofing lets an attacker credit deposits to an arbitrary address, which is a griefing vector even if it is not directly fund-draining. A complete fix addresses the [_msgSender()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L86-L92) mechanism generally, not only [withdraw()](https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions/blob/a32a3b23ae499267180366470a984cfe59ee2f9f/2-naive-receiver/src/NaiveReceiverPool.sol#L66-L73).

## References

- [Damn Vulnerable DeFi — Naive receiver](https://github.com/theredguild/damn-vulnerable-defi/tree/64fddf9f96de2782f8868898d68673acb295119c/src/naive-receiver)
- [EIP-712: hashing and signing typed structured data](https://eips.ethereum.org/EIPS/eip-712)
- [EIP-2771: Secure Protocol for Native Meta Transactions](https://eips.ethereum.org/EIPS/eip-2771)