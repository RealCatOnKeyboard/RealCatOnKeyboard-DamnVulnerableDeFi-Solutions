# Damn Vulnerable DeFi — Solutions

My personal walkthroughs of [Damn Vulnerable DeFi](https://www.damnvulnerabledefi.xyz/) challenges.
Each challenge lives in its own directory with the source, the exploit test, and a writeup.

## Structure

```
.
├── 1-unstoppable/
│   ├── src/              # challenge contracts (upstream, unmodified)
│   ├── test/             # exploit test
│   └── README.md         # writeup
├── lib/                  # shared dependencies (pinned via foundry.lock)
└── foundry.toml
```

## Prerequisites

- [Foundry](https://book.getfoundry.sh/getting-started/installation)

## Usage

Clone **with submodules** (the `lib/` dependencies are git submodules):

```bash
git clone --recurse-submodules https://github.com/RealCatOnKeyboard/RealCatOnKeyboard-DamnVulnerableDeFi-Solutions.git
```

If you already cloned without `--recurse-submodules`, initialize them:

```bash
git submodule update --init --recursive
```

Then run any challenge:

```bash
cd [challenge-number-challenge-name] #For example: cd 1-unstoppable
forge test
```

## Challenges

- [x] Unstoppable (1-unstoppable)
- [x] Naive Receiver (2-naive-receiver)
- [ ] Truster (3-truster)
- [ ] Side Entrance (4-side-entrance)
- [ ] The Rewarder (5-the-rewarder)
- [ ] Selfie (6-selfie)
- [ ] Compromised (7-compromised)
- [ ] Puppet (8-puppet)
- [ ] Puppet V2 (9-puppet-v2)
- [ ] Free Rider (10-free-rider)
- [ ] Backdoor (11-backdoor)
- [ ] Climber (12-climber)
- [ ] Wallet Mining (13-wallet-mining)
- [ ] Puppet V3 (14-puppet-v3)
- [ ] ABI Smuggling (15-abi-smuggling)
- [ ] Shards (16-shards)
- [ ] Curvy Puppet (17-curvy-puppet)
- [ ] Withdrawal (18-withdrawal)

## Disclaimer

> [!WARNING]
> All code is for educational purposes only. Do not deploy any of it to mainnet.