// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title English auction interface
/// @notice Minimal external surface for bidding, settlement, and refunds.
interface IEnglishAuction {
    /// @notice Place a payable bid at or above the current minimum.
    function bid() external payable;

    /// @notice Close the auction after the end time.
    function settle() external;

    /// @notice Withdraw a refund credited to the caller.
    function withdraw() external;
}

/// @title Time-boxed English auction
/// @notice Accepts increasing bids, tracks pull-based refunds, and settles to the seller.
contract EnglishAuction is IEnglishAuction {
    error AuctionNotStarted(uint256 startTime);
    error AuctionEnded(uint256 endTime);
    error AuctionStillOpen(uint256 endTime);
    error AlreadySettled();
    error SellerCannotBid();
    error BidTooLow(uint256 provided, uint256 minimum);
    error NothingToWithdraw();
    error TransferFailed();
    error InvalidConfiguration(string reason);
    error EmptyItem();
    error IndexOutOfBounds(uint256 index, uint256 length);

    event BidPlaced(address indexed bidder, uint256 amount, uint256 newHighestBid);
    event RefundQueued(address indexed bidder, uint256 amount);
    event Withdrawal(address indexed bidder, uint256 amount);
    event Settled(address indexed winner, uint256 amount, uint256 sellerProceeds);

    address public immutable seller;
    string public item;
    uint256 public immutable startTime;
    uint256 public immutable endTime;
    uint256 public immutable startingBid;
    uint256 public immutable minIncrement;

    address public highestBidder;
    uint256 public highestBid;
    uint256 public bidCount;
    bool public settled;

    mapping(address => uint256) public pendingReturns;
    mapping(address => bool) private bidderSeen;
    address[] private bidders;

    uint256 private constant MAX_DURATION = 365 days;

    /// @notice Creates an auction owned by the deployer.
    /// @param itemName Short label for the auctioned item.
    /// @param startingBid_ First acceptable bid in wei.
    /// @param minIncrement_ Minimum raise over the current leader in wei.
    /// @param duration Auction length in seconds.
    constructor(string memory itemName, uint256 startingBid_, uint256 minIncrement_, uint256 duration) {
        if (bytes(itemName).length == 0) revert EmptyItem();
        if (startingBid_ == 0) revert InvalidConfiguration('starting bid');
        if (minIncrement_ == 0) revert InvalidConfiguration('min increment');
        if (duration == 0) revert InvalidConfiguration('duration');
        if (duration > MAX_DURATION) revert InvalidConfiguration('duration too long');

        seller = msg.sender;
        item = itemName;
        startingBid = startingBid_;
        minIncrement = minIncrement_;
        startTime = block.timestamp;
        endTime = block.timestamp + duration;
    }

    modifier notSettled() {
        if (settled) revert AlreadySettled();
        _;
    }

    /// @notice Places a bid and queues the previous leader for a refund.
    function bid() external payable override notSettled {
        if (block.timestamp < startTime) revert AuctionNotStarted(startTime);
        if (block.timestamp >= endTime) revert AuctionEnded(endTime);
        if (msg.sender == seller) revert SellerCannotBid();

        uint256 minimum = minimumBid();
        if (msg.value < minimum) revert BidTooLow(msg.value, minimum);

        if (highestBidder != address(0)) {
            pendingReturns[highestBidder] += highestBid;
            emit RefundQueued(highestBidder, highestBid);
        }

        highestBidder = msg.sender;
        highestBid = msg.value;
        bidCount += 1;
        _recordBidder(msg.sender);
        emit BidPlaced(msg.sender, msg.value, highestBid);
    }

    /// @notice Settles the auction after the end time and pays the seller.
    function settle() external override notSettled {
        if (block.timestamp < endTime) revert AuctionStillOpen(endTime);
        settled = true;

        if (highestBidder == address(0)) {
            emit Settled(address(0), 0, 0);
            return;
        }

        uint256 amount = highestBid;
        (bool ok, ) = payable(seller).call{value: amount}("");
        if (!ok) revert TransferFailed();
        emit Settled(highestBidder, amount, amount);
    }

    /// @notice Withdraws a refund credited to the caller.
    function withdraw() external override {
        uint256 amount = pendingReturns[msg.sender];
        if (amount == 0) revert NothingToWithdraw();
        pendingReturns[msg.sender] = 0;
        (bool ok, ) = payable(msg.sender).call{value: amount}("");
        if (!ok) revert TransferFailed();
        emit Withdrawal(msg.sender, amount);
    }

    /// @notice Returns the next acceptable bid in wei.
    function minimumBid() public view returns (uint256) {
        if (settled) return 0;
        if (highestBid == 0) return startingBid;
        return highestBid + minIncrement;
    }

    /// @notice Returns true while bidding is allowed.
    function isOpen() public view returns (bool) {
        return !settled && block.timestamp >= startTime && block.timestamp < endTime;
    }

    /// @notice Returns seconds left before the auction closes.
    function timeRemaining() external view returns (uint256) {
        if (block.timestamp >= endTime) return 0;
        return endTime - block.timestamp;
    }

    /// @notice Returns the number of unique bidders.
    function bidderCount() external view returns (uint256) {
        return bidders.length;
    }

    /// @notice Returns the bidder at a specific index.
    function bidderAt(uint256 index) external view returns (address) {
        if (index >= bidders.length) revert IndexOutOfBounds(index, bidders.length);
        return bidders[index];
    }

    /// @notice Returns the pending refund for one account.
    function pendingReturnOf(address account) external view returns (uint256) {
        return pendingReturns[account];
    }

    /// @notice Returns pending refunds for a batch of accounts.
    function pendingReturnsFor(address[] calldata accounts) external view returns (uint256[] memory amounts) {
        amounts = new uint256[](accounts.length);
        for (uint256 i = 0; i < accounts.length; i++) {
            amounts[i] = pendingReturns[accounts[i]];
        }
    }

    /// @notice Returns a page of unique bidder addresses.
    function biddersSlice(uint256 offset, uint256 limit) external view returns (address[] memory page) {
        uint256 total = bidders.length;
        if (offset >= total) return new address[](0);
        uint256 end = offset + limit;
        if (end > total) end = total;
        page = new address[](end - offset);
        for (uint256 i = offset; i < end; i++) {
            page[i - offset] = bidders[i];
        }
    }

    /// @notice Returns a compact view of auction state.
    function auctionState()
        external
        view
        returns (
            address currentSeller,
            string memory currentItem,
            address currentLeader,
            uint256 currentBid,
            uint256 currentMinimum,
            uint256 remaining,
            bool open,
            bool finalized
        )
    {
        currentSeller = seller;
        currentItem = item;
        currentLeader = highestBidder;
        currentBid = highestBid;
        currentMinimum = minimumBid();
        remaining = block.timestamp >= endTime ? 0 : endTime - block.timestamp;
        open = isOpen();
        finalized = settled;
    }

    function _recordBidder(address account) private {
        if (!bidderSeen[account]) {
            bidderSeen[account] = true;
            bidders.push(account);
        }
    }
}
