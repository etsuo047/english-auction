# english-auction

A single-file English auction contract for Solidity 0.8.20 and newer. Bids are time-boxed, each new bid must clear the previous bid by a fixed increment, and outbid funds are withdrawn by bidders instead of being pushed back during bidding.

## Quick start

git clone https://github.com/etsuo047/english-auction.git
cd english-auction
./scripts/compile.sh

The script writes `EnglishAuction.bin` and `EnglishAuction.abi` into `build/`.

Example output:

$ ./scripts/compile.sh
solc, the solidity compiler commandline interface
Version: 0.8.20+commit.a1b79de6.Linux.g++
wrote artifacts to /path/to/english-auction/build

Deploy with four constructor arguments:

- item name, for example `vintage camera`
- starting bid in wei
- minimum increment in wei
- duration in seconds

## How it works

The deployer becomes the seller and the auction starts at deployment time. A bid must be at least `startingBid` when there is no leader, or `highestBid + minIncrement` after a leader exists. The previous leader's funds are recorded in `pendingReturns` and can be withdrawn at any time with `withdraw()`.

After `endTime`, anyone may call `settle()`. If there is a winner, the contract sends the winning bid to the seller and marks the auction finalized. If there are no bids, settlement simply closes the auction.

## Contract API

| Function | Purpose |
| --- | --- |
| `bid()` | Place a payable bid that meets the current minimum. |
| `settle()` | Close the auction after `endTime` and pay the seller. |
| `withdraw()` | Pull a refund recorded for the caller. |
| `minimumBid()` | Return the next acceptable bid amount. |
| `auctionState()` | Read seller, item, leader, bid, minimum, time left, and flags. |
| `biddersSlice(offset, limit)` | Page through unique bidder addresses. |
| `pendingReturnsFor(accounts)` | Batch-read pending refunds. |

Bids from the seller revert. Zero-value bids, early settlement, late bids, and repeated settlement all use custom errors.

## Build and test

The repository has no package manager or framework dependency. Run:

./scripts/compile.sh

That command is the same check used in CI: stock `solc` compiles the contract with `--bin --abi`. Review `docs/gas-notes.md` before changing storage or refund flow, and use `docs/deployment-checklist.md` for a manual deployment pass.

## Project layout

- `EnglishAuction.sol` - the self-contained auction contract
- `scripts/compile.sh` - solc build helper
- `docs/gas-notes.md` - storage and refund notes
- `docs/deployment-checklist.md` - pre-deploy checks
- `docs/bid-flow.md` - bid, outbid, and withdrawal walkthrough

## Limits and license

Refunds are pull-based, so bidders must call `withdraw()` to recover outbid funds. The contract does not support proxies, upgradeable storage, or ERC-721 settlement. Settlement transfers the full winning bid to the seller; no platform fee is taken. Released under the MIT license.
