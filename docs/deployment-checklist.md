# Deployment checklist

Use this list for a manual deployment against a test network before any production use.

## Before deploy

- Confirm the compiler version is 0.8.20 or newer.
- Run `./scripts/compile.sh` and inspect the generated ABI.
- Choose an item name that is short and unambiguous.
- Set `startingBid` in wei, not ether.
- Set `minIncrement` in wei and confirm it is greater than zero.
- Set `duration` in seconds and keep it at or below 365 days.
- Confirm the deployer account will act as the seller.

## Constructor arguments

| Argument | Type | Example |
| --- | --- | --- |
| item | string | `vintage camera` |
| startingBid | uint256 | `100000000000000000` |
| minIncrement | uint256 | `5000000000000000` |
| duration | uint256 | `604800` |

## After deploy

- Read `auctionState()` and verify seller, item, and end time.
- Place a small test bid from a non-seller account.
- Place a higher bid from a second account.
- Call `withdraw()` from the first bidder and confirm the refund.
- Wait for `endTime`, call `settle()`, and confirm the seller balance.
- Check that a second `settle()` call reverts with `AlreadySettled`.

## Operational notes

- Do not send funds directly to the contract; only `bid()` is payable.
- Keep the item description off-chain if it is longer than a short label.
- Publish the contract address and ABI after deployment so bidders can inspect the rules.
