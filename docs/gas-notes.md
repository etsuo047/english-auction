# Gas and storage notes

The auction stores one leader and one refund balance per outbid address. That keeps the hot path small: a new bid updates two storage slots for the new leader and one slot for the previous leader.

## Storage layout

| Slot group | Data | Notes |
| --- | --- | --- |
| Fixed | seller, item, startTime, endTime, startingBid, minIncrement | Written once in the constructor. |
| Live | highestBidder, highestBid, bidCount, settled | Updated during bids and settlement. |
| Refunds | pendingReturns, bidderSeen, bidders | Refund balances are pulled by bidders. |

`item` is a dynamic string and is read through `auctionState()`. Keep item names short to reduce deployment and view-call overhead.

## Bid path

A successful bid performs:

1. one timestamp comparison against `endTime`
2. one minimum-bid calculation
3. a refund credit for the previous leader, when present
4. leader and bid updates
5. unique-bidder tracking
6. one `BidPlaced` event

The refund credit is intentionally not a transfer. This avoids a failing recipient blocking the auction and keeps bid gas predictable.

## Settlement and withdrawal

`settle()` writes `settled = true` before sending funds to the seller. A failed seller transfer reverts the whole transaction, including the settled flag. `withdraw()` clears the caller's refund before the external call.

## Practical bounds

- Keep duration at or below 365 days; the constructor rejects longer windows.
- Keep item names under 128 bytes for predictable calldata and event costs.
- Batch view calls with `pendingReturnsFor` and `biddersSlice` when inspecting many addresses.
