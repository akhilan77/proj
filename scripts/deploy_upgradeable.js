/* eslint-disable no-console */
require('dotenv').config();
const { ethers, upgrades } = require("hardhat");

async function main() {
  const [deployer] = await ethers.getSigners();
  const admin = process.env.ADMIN_ADDRESS || deployer.address;
  const executor = process.env.EXECUTOR_ADDRESS || deployer.address;
  const pauser = process.env.PAUSER_ADDRESS || deployer.address;

  const Fsm = await ethers.getContractFactory("UpgradeableFsmContract");
  const proxy = await upgrades.deployProxy(Fsm, [deployer.address, admin, executor, pauser], { initializer: 'initialize' });
  await proxy.waitForDeployment();
  const impl = await upgrades.erc1967.getImplementationAddress(proxy.address);
  console.log("UpgradeableFsmContract proxy:", proxy.address);
  console.log("Implementation:", impl);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});


