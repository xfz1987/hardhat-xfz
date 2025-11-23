### 编译（检查配置是否正确）

npx hardhat compile

### 设置环境变量

pnpm hardhat keystore set SEPOLIA_RPC_URL
pnpm hardhat keystore set SEPOLIA_PRIVATE_KEY

### 部署

pnpm hardhat ignition deploy ignition/modules/EventTest.ts --network sepolia

### 验证一下，The Graph 才能使用

pnpm hardhat verify --network sepolia 合约地址
