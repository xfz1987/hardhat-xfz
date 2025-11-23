// SPDX-License-Identifier: MIT
pragma solidity >=0.7.0 <0.9.0;

contract EventTest {
    mapping(address => uint256) public _balances;
    address public owner; // 记录部署者地址

    event Transfer(address indexed _from, address indexed _to, uint256 _value);

    constructor() {
        owner = msg.sender; // 记录部署者地址
        _balances[msg.sender] = 10000; // 给部署者初始余额
    }

    // 仅部署者可调用的转账函数
    function ownerTransfer(address to, uint amount) external onlyOwner {
        _transfer(msg.sender, to, amount);
    }

    // 内部转账逻辑
    function _transfer(address from, address to, uint256 amount) internal {
        require(from != address(0), "Transfer from zero address");
        require(to != address(0), "Transfer to zero address");
        require(_balances[from] >= amount, "Insufficient balance");

        _balances[from] -= amount;
        _balances[to] += amount;

        emit Transfer(from, to, amount);
    }

    // 修饰符：仅所有者可调用
    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner can call this function");
        _;
    }
}
