/* eslint-disable no-console */
const { ethers } = require("hardhat");

async function main() {
  const [owner, admin, executor, pauser] = await ethers.getSigners();
  console.log("Accounts:", { owner: owner.address, admin: admin.address, executor: executor.address, pauser: pauser.address });

  const Fsm = await ethers.getContractFactory("FsmContract");
  const fsm = await Fsm.deploy(owner.address, admin.address, executor.address, pauser.address);
  await fsm.waitForDeployment();
  console.log("Deployed FsmContract:", fsm.address);

  const names = ["Init","Pending","Active","Paused","Completed","Cancelled"]; 
  const getState = async () => names[Number(await fsm.state())];

  console.log("State:", await getState());
  await (await fsm.connect(executor).toPending(ethers.ZeroHash)).wait();
  console.log("toPending() ->", await getState());

  await (await fsm.connect(executor).toActive(ethers.ZeroHash)).wait();
  console.log("toActive() ->", await getState());

  await (await fsm.connect(pauser).pause(ethers.ZeroHash)).wait();
  console.log("pause() ->", await getState());

  await (await fsm.connect(executor).unpause(ethers.ZeroHash)).wait();
  console.log("unpause() ->", await getState());

  await (await fsm.connect(executor).complete(ethers.ZeroHash)).wait();
  console.log("complete() ->", await getState());
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});


