// SPDX-License-Identifier: AUEB
pragma solidity 0.8.24;

import "./SealedBidAuction.sol";

contract User {
    function send(address to, bytes calldata data) external payable {
        (bool ok, ) = to.call{value: msg.value}(data);
        require(ok);
    }
}

contract AllTests {
    SealedBidAuction public auction; // this contract is the owner
    User alice = new User();
    User bob = new User();
    User carol = new User();
    User dave = new User();
    User eric = new User();

    uint256 public lastStepPassed;
    uint256 biddingEnd;
    uint256 revealEnd;

    modifier createSealedBidAuction() {
    auction = new SealedBidAuction(); // this contract is the owner
    _;                                // now run the test
    }

    function t001_rejectAuctionCreationBySomeoneOtherThanTheOwner() public createSealedBidAuction{
        require(!asUser(bob, 0, start(1000, 60, 60, 60)), "Only the owner can start an auction!");
    }

    function t002_rejectStartingAuctionWithZeroStartingBid() public createSealedBidAuction{
        require(!asOwner(0, start(0, 60, 60, 60)), "Cannot start auction with zero starting bid!");
    }

    function t003_rejectStartingTwoAuctionsAtTheSameTime() public createSealedBidAuction{
        asOwner(0, start(100, 60, 60, 60));
        require(!asOwner(0, start(300, 60, 60, 60)), "Cannot start two auctions at the same time!");
    }

    function t004_rejectOwnerCommitment() public payable createSealedBidAuction{
        require(msg.value == 100, "send 100 wei");
        asOwner(0, start(100, 30, 30, 60));
        require(!asOwner(100, commit(User((address(this))), 200)), "Owner cannot commit!");
    }

    function t005_acceptUserCommitment() public payable createSealedBidAuction{
        require(msg.value == 100, "send 100 wei");
        asOwner(0, start(100, 60, 60, 60));
        require(asUser(alice, 100, commit(alice, 200)), "Users can commit!");
    }

    function t006_rejectBiddingBeforeBiddingPhase() public payable createSealedBidAuction{
        require(msg.value == 100, "send 100 wei");
        require(!asUser(alice, 100, commit(alice, 200)), "Cannot commit before bidding phase has started!");
    }

    function t007_rejectRevealBeforeRevealPhase() public payable createSealedBidAuction{
        require(msg.value == 100, "send 100 wei");
        asOwner(0, start(100, 60, 60, 60));
        asUser(alice, 100, commit(alice, 200));
        require(!asUser(alice, 0, reveal(200)), "Cannot reveal before reveal phase has started!");
    }

    function t008_rejectRevealBeforeBiddingPhase() public createSealedBidAuction{
        require(!asUser(alice, 0, reveal(200)), "Cannot reveal before reveal phase has started!");
    }

    function t009_revealPhaseSetUp() public payable createSealedBidAuction{
        require(msg.value == 500, "send 100 wei");
        asOwner(0, start(100, 5, 40, 60));
        require(asUser(alice, 100, commit(alice, 200)), "");
        require(asUser(bob, 100, commit(bob, 99)), "");
        require(asUser(carol, 100, commit(carol, 101)), "");
        require(asUser(dave, 100, commit(dave, 200)), "");
        require(asUser(carol, 100, commit(carol, 199)), "");
    }

    function t010_rejectRevealByUserThatDidntBid() public {
        require(!asUser(eric, 0, reveal(199)), "Cannot reveal if user did not commit!");
    }

    function t011_rejectLateCommit() public payable {
        require(!asUser(eric, 100, commit(eric, 850)), "Cannot commit past the bidding deadline!");
    }

    function t012_rejectRevealWithWrongHash() public {
        require(!asUser(dave, 0, reveal(10000)), "You cannot reveal more that you commited!");
    }

    function t013_rejectDoubleReveal() public {
        require(asUser(dave, 0, reveal(200)), "");
        require(!asUser(dave, 0, reveal(200)), "Same user cannot reveal twice!");
    }

    function t014_rejectRevealThatHasTotalAmountLessThanStartingBid() public {
         require(!asUser(bob, 0, reveal(90)), "Amount should be equal or greater than starting bid!!");
    }

    function t015_acceptReveals() public {
        require(asUser(carol, 0, reveal(199)), "");
        require(asUser(alice, 0, reveal(200)), "");
    }

    function t016_rejectStartingNewAuctionWhilePreviousOneIsRunning() public{
        require(!asOwner(0, start(300, 60, 60, 60)), "Cannot start auction while previous one is running!");
    }

    function t017_hideWinnerFromUsersBeforeFinalized() public view{
        (,,,,address winner, uint256 winningBid,) = getAuction(1);
        require(winner == address(0), "winner is hidden");
        require(winningBid == 0, "winningBid is hidden");
    }

    function t018_rejectEarlyFinalizeCall() public {
        require(!asUser(bob, 0, finalizeCall()), "Cannot call finalize until reveal deadline is reached!");
    }

    function t019_checkWinnerAndWinningBidValidity() public{
        require(asUser(bob, 0, finalizeCall()), "AAAAAAAA");
        (,,,,address winner, uint256 winningBid,) = getAuction(1);
        require(winner == address(alice), "Winner is Alice!");
        require(winningBid == 200, "Winning Bid is 200!");
    }




    function asUser(User user, uint256 value, bytes memory data) private returns (bool) {
        try user.send{value: value}(address(auction), data) {
            return true;
        } catch {
            return false;
        }
    }

    function asOwner(uint256 value, bytes memory data) private returns (bool ok) {
        (ok, ) = address(auction).call{value: value}(data);
    }

    function start(uint256 price, uint256 b, uint256 r, uint256 f) private pure returns (bytes memory) {
        return abi.encodeCall(SealedBidAuction.startAuction, (price, b, r, f));
    }

    function commit(User user, uint256 amount) private pure returns (bytes memory) {
        bytes32 h = keccak256(abi.encode(uint256(1), address(user), amount, bytes32("secret"), bytes32("salt")));
        return abi.encodeCall(SealedBidAuction.commitBid, (h));
    }

    function reveal(uint256 amount) private pure returns (bytes memory) {
        return abi.encodeCall(SealedBidAuction.revealBid, (amount, "secret", "salt"));
    }

    function getAuction(uint256 id) private view returns (uint256 startingBid,uint256 biddingDeadline, uint256 revealDeadline, uint256 paymentDeadline, address winner, uint256 winningBid, ISealedBidAuction.Phase Phase) {
        return auction.getAuction(id);
    }

    function finalizeCall() private pure returns (bytes memory) {
    return abi.encodeCall(SealedBidAuction.finalize, ());
}
}
