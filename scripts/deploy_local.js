/* eslint-disable no-console */
const { ethers } = require("hardhat");

async function main() {
  const [deployer, admin, executor, pauser] = await ethers.getSigners();
  console.log("Deploying with:", deployer.address);

  const Fsm = await ethers.getContractFactory("FsmContract");
  const fsm = await Fsm.deploy(deployer.address, admin.address, executor.address, pauser.address);
  await fsm.waitForDeployment();
  console.log("FsmContract deployed:", fsm.address);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});


