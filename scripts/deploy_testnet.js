/* eslint-disable no-console */
require('dotenv').config();
const { ethers } = require("hardhat");

async function main() {
  const [deployer] = await ethers.getSigners();
  const admin = process.env.ADMIN_ADDRESS || deployer.address;
  const executor = process.env.EXECUTOR_ADDRESS || deployer.address;
  const pauser = process.env.PAUSER_ADDRESS || deployer.address;

  console.log("Network:", (await ethers.provider.getNetwork()).name);
  console.log("Deployer:", deployer.address);

  const Fsm = await ethers.getContractFactory("FsmContract");
  const fsm = await Fsm.deploy(deployer.address, admin, executor, pauser);
  await fsm.waitForDeployment();
  console.log("FsmContract deployed:", fsm.address);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});


