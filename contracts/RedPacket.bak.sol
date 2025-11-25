// SPDX-License-Identifier: GPL-3.0
pragma solidity >=0.7.0 <0.9.0;

contract RedPacketBak {
    // define the owner of redpacket.
    address payable public owner;
    // define total amount of redpacket.
    uint256 public totalAmount;
    // define the total count of redpacket
    // uint256 public count;
    // define the amount of offer packet
    uint256 public offeringAmount;
    // define the count of offering packet
    uint256 public offeringCount;
    // define the current packet or packets is in process or not
    // uint256 public isInProcess;
    // define the flag which is equal amount for each redpacket or not.
    bool isEqual;
    // define a mapping for marking the account which had gotten redpacket
    mapping(address => bool) isGrabbed;

    constructor() payable {
        owner = payable(msg.sender);
        // count = 20;
        totalAmount = 1000;
        offeringAmount = 0;
        offeringCount = 0;
        // isInProcess = false;
    }

    event RedPacketOffered(
        address indexed owner,
        uint256 count,
        uint256 amount,
        bool isEqual,
        uint256 timestamp
    );

    event RedPacketGrabbed(
        address indexed account,
        uint256 amount,
        uint256 timestamp
    );

    event RedPacketRecycled(
        address indexed owner,
        uint256 amount,
        uint256 timestamp
    );

    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner can offer redpacket.");
        _;
    }

    function offerRedPacket(
        uint256 _count,
        uint256 _amount,
        bool _isEqual
    ) public onlyOwner {
        require(_count > 0, "Total packets must be greater than 0");
        // require(_count <= count, "Total packets must less than or equal the current remaining total count of redPacket");
        require(_amount > 0, "Total amount must be greater than zero");
        require(
            _amount <= totalAmount,
            "Total amount must be less than or equal the current remaining total amount of redPacke"
        );

        offeringAmount = _amount;
        offeringCount = _count;
        isEqual = _isEqual;

        emit RedPacketOffered(
            owner,
            _count,
            _amount,
            _isEqual,
            block.timestamp
        );
    }

    // grab packet
    function grabRedPacket() public {
        require(!isGrabbed[msg.sender], "You have already grabbed a packet");
        require(offeringCount > 0, "No remaining packets");
        require(offeringAmount > 0, "Current packets have grabbed");
        require(totalAmount > 0, "RedPacket activity has been finished");
        isGrabbed[msg.sender] = true;

        // the amount in every packet
        uint256 amount;
        if (isEqual) {
            amount = offeringAmount / offeringCount;
        } else {
            if (offeringCount == 1) {
                amount = offeringAmount;
            } else {
                uint256 random = (uint256(
                    keccak256(
                        abi.encodePacked(
                            msg.sender,
                            owner,
                            offeringCount,
                            offeringAmount,
                            block.timestamp
                        )
                    )
                ) % 8) + 1;
                amount = (offeringAmount * random) / 10;
            }
        }
        payable(msg.sender).transfer(amount);
        offeringCount--;
        offeringAmount -= amount;
        totalAmount -= amount;
        emit RedPacketGrabbed(msg.sender, amount, block.timestamp);
    }

    // Recycle the ungradded packets
    function recycleUngraddedPacket() public onlyOwner {
        require(offeringCount > 0, "No remaining packets to reclaim");
        uint256 amount = offeringAmount;
        offeringCount = 0;
        offeringAmount = 0;
        (bool success, ) = owner.call{value: amount}("");
        require(success, "Recycle failed");
        emit RedPacketRecycled(owner, amount, block.timestamp);
    }

    // account the real amount eth
    function getBalance() public view returns (uint256) {
        return address(this).balance;
    }

    // query some acoout has grabRedPacket or not.
    function hasGrabbed(address _account) public view returns (bool) {
        return isGrabbed[_account];
    }

    function isOver() public view returns (bool) {
        // 假设count和totalAmount应该是非负的
        return
            // (count == 0) ||
            (totalAmount == 0) || (offeringCount == 0) || (offeringAmount == 0);
    }
}
