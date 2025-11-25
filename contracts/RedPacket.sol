// SPDX-License-Identifier: GPL-3.0
pragma solidity >=0.7.0 <0.9.0;

/**
 * @title RedToken 接口
 * @dev ERC20代币接口，用于与RedToken合约交互
 */
interface RedToken {
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(
        address from,
        address to,
        uint256 amount
    ) external returns (bool);
    function allowance(
        address owner,
        address spender
    ) external view returns (uint256);
}

/**
 * @title RedPacket 红包合约
 * @notice 用于创建和领取ERC20代币红包的智能合约
 * @dev 支持平分和随机两种红包模式
 *
 * 使用方法：
 * 1. 部署RedPacket合约，传入RedToken地址: 0x853932B2Fb0eD2D9DCc77c4dB6665a3A8504F7cF
 * 2. 发红包前需授权: RedToken.approve(RedPacketAddress, amount)
 * 3. 调用sendPacket创建红包
 * 4. 用户调用claim领取红包
 * 5. 过期后可调用recycle回收剩余代币
 */
contract RedPacket {
    // RedToken合约实例，用于转账ERC20代币
    RedToken public token;

    // 合约所有者地址，只有所有者可以发红包和回收
    address public owner;

    // 红包ID计数器，从1开始递增
    uint256 public nextPacketId = 1;

    // 按红包ID分别记录每个用户的领取状态：红包ID => 用户地址 => 是否已领取
    mapping(uint256 => mapping(address => bool)) public hasClaimed;

    /**
     * @dev 红包数据结构
     * @param totalAmount 红包剩余总金额（会随着领取而减少）
     * @param remainCount 剩余可领取次数
     * @param expireAt 过期时间戳（Unix时间）
     * @param isEqual true=平分模式，false=随机模式
     * @param exists 红包是否存在的标记
     */
    struct Packet {
        uint256 totalAmount;
        uint256 remainCount;
        uint256 expireAt;
        bool isEqual;
        bool exists;
    }

    // 红包ID => 红包数据的映射
    mapping(uint256 => Packet) public packets;

    // ---------------- Events 事件定义 ----------------

    /**
     * @dev 红包创建事件
     * @param packetId 红包ID
     * @param sender 发送者地址
     * @param amount 红包总金额
     * @param count 可领取总次数
     * @param isEqual 是否平分模式
     * @param expireAt 过期时间
     */
    event PacketCreated(
        uint256 indexed packetId,
        address indexed sender,
        uint256 amount,
        uint256 count,
        bool isEqual,
        uint256 expireAt
    );

    /**
     * @dev 红包领取事件
     * @param packetId 红包ID
     * @param claimer 领取者地址
     * @param amount 领取到的金额
     */
    event PacketClaimed(
        uint256 indexed packetId,
        address indexed claimer,
        uint256 amount
    );

    /**
     * @dev 红包回收事件
     * @param packetId 红包ID
     * @param amountReturned 返回给所有者的金额
     */
    event PacketRecycled(uint256 indexed packetId, uint256 amountReturned);

    /**
     * @dev 红包过期标记事件
     * @param packetId 红包ID
     */
    event PacketExpired(uint256 indexed packetId);

    /**
     * @dev 构造函数
     * @param tokenAddr RedToken合约地址（例如: 0x853932B2Fb0eD2D9DCc77c4dB6665a3A8504F7cF）
     */
    constructor(address tokenAddr) {
        token = RedToken(tokenAddr);
        owner = msg.sender;
    }

    // ---------------- 发红包 ----------------

    /**
     * @notice 创建红包（仅所有者可调用）
     * @dev ⚠️ 调用前必须先执行: RedToken.approve(RedPacketAddress, amount)
     * @param amount 红包总金额（代币数量）
     * @param count 可领取总次数（红包个数）
     * @param isEqual true=平分模式，false=随机模式
     * @param expireAt 过期时间戳（Unix时间，秒）
     * @return packetId 创建的红包ID
     */
    function sendPacket(
        uint256 amount,
        uint256 count,
        bool isEqual,
        uint256 expireAt
    ) external returns (uint256 packetId) {
        // 权限检查：仅合约所有者可发红包
        require(msg.sender == owner, "Only owner");

        // 时间检查：过期时间必须晚于当前时间
        require(block.timestamp < expireAt, "Expire time invalid");

        // 参数验证：金额和数量必须大于0
        require(amount > 0 && count > 0, "Invalid args");

        // 余额检查：确保发送者有足够的代币
        require(token.balanceOf(msg.sender) >= amount, "Not enough tokens");

        // 重要：从发送者转账到合约
        // 需要提前授权：token.approve(address(this), amount)
        bool success = token.transferFrom(msg.sender, address(this), amount);
        require(success, "Transfer failed");

        // 生成新红包ID并递增计数器
        packetId = nextPacketId++;

        // 创建红包数据
        packets[packetId] = Packet({
            totalAmount: amount, // 初始总金额
            remainCount: count, // 初始可领取次数
            expireAt: expireAt, // 过期时间
            isEqual: isEqual, // 分配模式
            exists: true // 标记红包存在
        });

        // 触发红包创建事件
        emit PacketCreated(
            packetId,
            msg.sender,
            amount,
            count,
            isEqual,
            expireAt
        );
        return packetId;
    }

    // ---------------- 抢红包 ----------------

    /**
     * @notice 领取红包
     * @dev 用户可以领取不同的红包，但每个红包只能领取一次
     * @param packetId 要领取的红包ID
     */
    function claim(uint256 packetId) external {
        // 检查用户是否已领取过此红包
        require(
            !hasClaimed[packetId][msg.sender],
            "Already claimed this packet"
        );

        // 获取红包数据（使用storage引用，可修改原数据）
        Packet storage p = packets[packetId];

        // 红包存在性检查
        require(p.exists, "No packet");

        // 过期检查：红包必须在有效期内
        require(block.timestamp < p.expireAt, "Packet expired");

        // 剩余次数检查：红包必须还有剩余
        require(p.remainCount > 0, "No remain");

        // 计算本次领取金额
        uint256 getAmount;

        if (p.isEqual) {
            // 平分模式：剩余金额 / 剩余次数
            // 最后一个红包获得所有剩余金额，避免精度损失
            if (p.remainCount == 1) {
                getAmount = p.totalAmount;
            } else {
                getAmount = p.totalAmount / p.remainCount;
            }
        } else {
            // 随机模式
            if (p.remainCount == 1) {
                // 最后一个红包：获得所有剩余金额
                getAmount = p.totalAmount;
            } else {
                // 随机金额：0 ~ (平均值 * 2)
                // 使用多个参数生成随机数，增加预测难度
                uint256 max = (p.totalAmount / p.remainCount) * 2;
                getAmount =
                    uint256(
                        keccak256(
                            abi.encodePacked(
                                block.timestamp,
                                block.prevrandao, // 使用 prevrandao 增加随机性
                                msg.sender,
                                packetId,
                                p.totalAmount,
                                p.remainCount
                            )
                        )
                    ) %
                    max;

                // 边界处理：确保金额至少为1
                if (getAmount == 0) getAmount = 1;

                // 边界处理：确保不会超过剩余总额（留至少1给后续）
                if (getAmount >= p.totalAmount) getAmount = p.totalAmount - 1;
            }
        }

        // 标记用户已领取此红包（先标记防止重入攻击）
        hasClaimed[packetId][msg.sender] = true;

        // 更新红包状态：扣减金额和次数
        p.totalAmount -= getAmount;
        p.remainCount -= 1;

        // 转账代币给领取者
        bool success = token.transfer(msg.sender, getAmount);
        require(success, "Transfer failed");

        // 触发领取事件
        emit PacketClaimed(packetId, msg.sender, getAmount);
    }

    // ---------------- 回收红包 ----------------

    /**
     * @notice 回收红包剩余金额（仅所有者可调用）
     * @dev 可回收未过期的红包，将剩余代币返回给owner
     * @param packetId 要回收的红包ID
     */
    function recycle(uint256 packetId) external {
        // 权限检查：仅所有者可回收
        require(msg.sender == owner, "Only owner");

        // 获取红包数据
        Packet storage p = packets[packetId];

        // 红包存在性检查
        require(p.exists, "No packet");

        // 获取剩余金额（未过期也可手动回收）
        uint256 amount = p.totalAmount;

        // 必须有剩余金额才能回收
        require(amount > 0, "No amount");

        // 清空红包数据
        p.totalAmount = 0;
        p.remainCount = 0;

        // 将剩余代币转回给所有者
        bool success = token.transfer(owner, amount);
        require(success, "Transfer failed");

        // 触发回收事件
        emit PacketRecycled(packetId, amount);
    }

    // ---------------- 自动标记过期（前端可调用） ----------------

    /**
     * @notice 标记红包为过期状态
     * @dev 任何人都可以调用，仅用于触发事件通知前端
     * @param packetId 要标记的红包ID
     */
    function markExpired(uint256 packetId) external {
        // 获取红包数据
        Packet storage p = packets[packetId];

        // 红包存在性检查
        require(p.exists, "No packet");

        // 必须已经过期才能标记
        require(block.timestamp >= p.expireAt, "Not expired yet");

        // 触发过期事件（不修改状态，仅用于通知）
        emit PacketExpired(packetId);
    }

    // ---------------- 查询函数 ----------------

    /**
     * @notice 查询合约持有的 RedToken 余额
     * @return 合约当前持有的代币数量
     */
    function getContractTokenBalance() external view returns (uint256) {
        return token.balanceOf(address(this));
    }

    /**
     * @notice 查询某地址授权给本合约的代币额度
     * @param _owner 代币所有者地址
     * @return 授权给本合约的代币数量
     */
    function getAllowance(address _owner) external view returns (uint256) {
        return token.allowance(_owner, address(this));
    }

    /**
     * @notice 查询某地址的 RedToken 余额
     * @param account 要查询的地址
     * @return 该地址拥有的代币数量
     */
    function getTokenBalance(address account) external view returns (uint256) {
        return token.balanceOf(account);
    }
}
