// SPDX-License-Identifier: AUEB
pragma solidity 0.8.24;

import "./ISealedBidAuction.sol";
import "hardhat/console.sol";

contract SealedBidAuction is ISealedBidAuction {

    address private contractOwner;

    struct Auction{
        uint256 id;
        uint256 startingBid;
        uint256 startTime;
        uint256 biddingDuration;
        uint256 revealDuration;
        uint256 finalizationDuration;
        uint256 biddingDeadline;
        uint256 revealDeadline;
        uint256 paymentDeadline;
        address winnerAddress;
        uint256 winningBid;
        uint256 winnerCommitmentNumber;
        Phase phase;
        bool finalizeIsCalled;
        uint256 commitmentCounter;
    }

    struct Bid{
        bytes32 commitment;
        uint256 commitmentNumber;
        bool revealedOnTime;
        uint256 revealedAmount;
    }

    struct Deposit{
        uint256 totalAmount;
    }

    mapping (address => mapping(uint256 => Bid)) userBiddings;

    mapping(address => mapping(uint256 => Deposit)) userDeposits;

    mapping (address => uint256) withdrawableBalances;

    Auction[] auctionsList;

    function owner() external view returns (address){
        return contractOwner;
    }

    function auctionId() external view returns (uint256){
        if (auctionsList.length == 0){
            return 0;
        }

        Auction memory lastAuction = auctionsList[auctionsList.length-1];
        return lastAuction.id;
    }

     function startAuction(
        uint256 startingBid,
        uint256 biddingDuration,
        uint256 revealDuration,
        uint256 finalizationDuration
    ) external{
        if (msg.sender != contractOwner){
            revert();
        }

        if (auctionsList.length >= 1){
            Auction memory lastAuction = auctionsList[auctionsList.length - 1];
            if (lastAuction.phase != Phase.Failed && lastAuction.phase != Phase.Successful){
                revert();
            }

        }

        if(startingBid <=0 || biddingDuration <= 0 || revealDuration <= 0 || finalizationDuration <= 0){
            revert();
        }

        uint256 newId = getLastAuctionId() + 1;
        Auction storage auction = auctionsList.push();
        auction.id = newId;
        auction.startingBid = startingBid;
        auction.phase = Phase.Bidding;
        auction.biddingDuration = biddingDuration;
        auction.revealDuration = revealDuration;
        auction.finalizationDuration = finalizationDuration;
        auction.startTime = block.timestamp;
        auction.biddingDeadline = auction.startTime + auction.biddingDuration;
        auction.revealDeadline = auction.biddingDeadline + auction.revealDuration;
        auction.finalizeIsCalled = false;
    }

    function commitBid(bytes32 commitment) external payable{
       Auction storage currentAuction = getCurrentAuction();
        if (msg.sender == contractOwner){
            revert();
        }

        if (currentAuction.phase != Phase.Bidding){
            revert();
        }

        if(block.timestamp >= currentAuction.biddingDeadline){
            revert();
        }

        if (msg.value != currentAuction.startingBid){
            revert();
        }

        userBiddings[msg.sender][currentAuction.id].commitment = commitment; 
        currentAuction.commitmentCounter = currentAuction.commitmentCounter + 1; 
        userBiddings[msg.sender][currentAuction.id].commitmentNumber = currentAuction.commitmentCounter; 
        userDeposits[msg.sender][currentAuction.id].totalAmount =  userDeposits[msg.sender][currentAuction.id].totalAmount + msg.value;
    }

    function revealBid(uint256 amount, bytes32 secret, bytes32 salt) external{

        Auction storage currentAuction = getCurrentAuction();

        if (msg.sender == contractOwner){
            revert();
        }

        if ((block.timestamp < currentAuction.biddingDeadline)){
            revert();
        }

        if (currentAuction.finalizeIsCalled){
            revert();
        }

        if(userBiddings[msg.sender][currentAuction.id].commitment == 0){
            revert();
        }

        if(userBiddings[msg.sender][currentAuction.id].revealedOnTime == true){
            revert();
        }

        bytes32 revealHash = keccak256(abi.encode(currentAuction.id, msg.sender, amount, secret, salt));

        console.logBytes32(revealHash);
        
        if (revealHash != userBiddings[msg.sender][currentAuction.id].commitment){
            revert();
        }

        if (currentAuction.startingBid > amount){
            revert();
        }
        currentAuction.phase = Phase.Revealing;
        userBiddings[msg.sender][currentAuction.id].revealedOnTime = true;
        userBiddings[msg.sender][currentAuction.id].revealedAmount = amount;

        if (userBiddings[msg.sender][currentAuction.id].revealedAmount > currentAuction.winningBid){
            currentAuction.winningBid = userBiddings[msg.sender][currentAuction.id].revealedAmount;
            currentAuction.winnerAddress = msg.sender;
            currentAuction.winnerCommitmentNumber = userBiddings[msg.sender][currentAuction.id].commitmentNumber;
        }
        else if ((userBiddings[msg.sender][currentAuction.id].revealedAmount == currentAuction.winningBid) && ((userBiddings[msg.sender][currentAuction.id].commitmentNumber < currentAuction.winnerCommitmentNumber))){
            currentAuction.winnerAddress = msg.sender;
            currentAuction.winnerCommitmentNumber = userBiddings[msg.sender][currentAuction.id].commitmentNumber;
        }
        console.log(currentAuction.winnerCommitmentNumber);
        console.log(currentAuction.winnerAddress);

    }

    function finalize() external{
        Auction storage currentAuction = getCurrentAuction();

        if ((block.timestamp < currentAuction.revealDeadline)){
            revert();
        }

        if (!currentAuction.finalizeIsCalled){
            currentAuction.finalizeIsCalled = true;
        }
    }

    function payWinningBid() external payable{

    }

    function withdraw() external{

    }

    function withdrawableBalance(address account) external view returns (uint256){

    }

    function getAuction(uint256 id) external view returns (
        uint256 startingBid,
        uint256 biddingDeadline,
        uint256 revealDeadline,
        uint256 paymentDeadline,
        address winner,
        uint256 winningBid,
        Phase phase
    ){
        Auction storage auction;
        if ((id > auctionsList.length) || (id == 0)){
            revert();
        }

       auction = auctionsList[id - 1];
        
        if (!auction.finalizeIsCalled){
             return (auction.startingBid, auction.biddingDeadline, auction.revealDeadline, 100, address(0), 0, auction.phase);
        }
        return (auction.startingBid, auction.biddingDeadline, auction.revealDeadline, 100, auction.winnerAddress, auction.winningBid, auction.phase);
    }

    function getLastAuctionId() private view returns(uint256){
        if (auctionsList.length == 0){
            return 0;
        }

        Auction memory lastAuction = auctionsList[auctionsList.length-1];
        return lastAuction.id;
    }

    function getCurrentAuction() private view returns(Auction storage){
        if (auctionsList.length != 0){
            return auctionsList[auctionsList.length - 1];
        }

        revert();
    }

    constructor(){
        contractOwner = msg.sender;
    }

}

