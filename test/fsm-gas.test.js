const { ethers } = require("hardhat");

describe("FsmContract: gas snapshots", function () {
  async function deployFixture() {
    const [owner, admin, executor, pauser] = await ethers.getSigners();
    const Fsm = await ethers.getContractFactory("FsmContract");
    const fsm = await Fsm.deploy(owner.address, admin.address, executor.address, pauser.address);
    await fsm.waitForDeployment();
    return { fsm, owner, admin, executor, pauser };
  }

  it("gas: Init->Pending->Active->Completed", async () => {
    const { fsm, executor } = await deployFixture();
    await (await fsm.connect(executor).toPending(ethers.ZeroHash)).wait();
    await (await fsm.connect(executor).toActive(ethers.ZeroHash)).wait();
    await (await fsm.connect(executor).complete(ethers.ZeroHash)).wait();
  });
});


