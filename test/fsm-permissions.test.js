const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("FsmContract: permissions & errors", function () {
  async function deployFixture() {
    const [owner, admin, executor, pauser, other] = await ethers.getSigners();
    const Fsm = await ethers.getContractFactory("FsmContract");
    const fsm = await Fsm.deploy(owner.address, admin.address, executor.address, pauser.address);
    await fsm.waitForDeployment();
    return { fsm, owner, admin, executor, pauser, other };
  }

  it("executor or owner can move pending->active", async () => {
    const { fsm, executor, owner, other } = await deployFixture();
    await fsm.connect(executor).toPending(ethers.ZeroHash);
    await expect(fsm.connect(executor).toActive(ethers.ZeroHash)).to.emit(fsm, 'StateTransition');
    await fsm.connect(owner).toPending(ethers.ZeroHash).catch(() => {}); // incorrect state now
    await expect(fsm.connect(other).toActive(ethers.ZeroHash)).to.be.revertedWithCustomError(fsm, 'Unauthorized');
  });

  it("pauser can pause only from Active", async () => {
    const { fsm, pauser, executor } = await deployFixture();
    await expect(fsm.connect(pauser).pause(ethers.ZeroHash)).to.be.revertedWithCustomError(fsm, 'NotInState');
    await fsm.connect(executor).toPending(ethers.ZeroHash);
    await fsm.connect(executor).toActive(ethers.ZeroHash);
    await expect(fsm.connect(pauser).pause(ethers.ZeroHash)).to.emit(fsm, 'StateTransition');
  });

  it("kill switch blocks non-admin transitions", async () => {
    const { fsm, executor, admin } = await deployFixture();
    await fsm.connect(executor).toPending(ethers.ZeroHash);
    await fsm.connect(admin).toggleKillSwitch(true);
    await expect(fsm.connect(executor).toActive(ethers.ZeroHash)).to.be.revertedWithCustomError(fsm, 'KillSwitchEngaged');
    await fsm.connect(admin).toggleKillSwitch(false);
    await expect(fsm.connect(executor).toActive(ethers.ZeroHash)).to.emit(fsm, 'StateTransition');
  });
});


