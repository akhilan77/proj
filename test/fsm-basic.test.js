const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("FsmContract: basic transitions", function () {
  async function deployFixture() {
    const [owner, admin, executor, pauser, other] = await ethers.getSigners();
    const Fsm = await ethers.getContractFactory("FsmContract");
    const fsm = await Fsm.deploy(owner.address, admin.address, executor.address, pauser.address);
    await fsm.waitForDeployment();
    return { fsm, owner, admin, executor, pauser, other };
  }

  it("starts in Init", async () => {
    const { fsm } = await deployFixture();
    expect(await fsm.state()).to.equal(0); // State.Init
  });

  it("Init -> Pending -> Active -> Completed", async () => {
    const { fsm, executor } = await deployFixture();
    await expect(fsm.connect(executor).toPending(ethers.ZeroHash))
      .to.emit(fsm, 'StateTransition');
    expect(await fsm.state()).to.equal(1);

    await expect(fsm.connect(executor).toActive(ethers.ZeroHash))
      .to.emit(fsm, 'StateTransition');
    expect(await fsm.state()).to.equal(2);

    await expect(fsm.connect(executor).complete(ethers.ZeroHash))
      .to.emit(fsm, 'StateTransition');
    expect(await fsm.state()).to.equal(4);
  });

  it("Active -> Paused -> Active via pauser and executor", async () => {
    const { fsm, executor, pauser } = await deployFixture();
    await fsm.connect(executor).toPending(ethers.ZeroHash);
    await fsm.connect(executor).toActive(ethers.ZeroHash);

    await expect(fsm.connect(pauser).pause(ethers.ZeroHash))
      .to.emit(fsm, 'StateTransition');
    expect(await fsm.state()).to.equal(3);

    await expect(fsm.connect(executor).unpause(ethers.ZeroHash))
      .to.emit(fsm, 'StateTransition');
    expect(await fsm.state()).to.equal(2);
  });

  it("Any -> Cancelled requires admin/owner", async () => {
    const { fsm, executor, admin, other } = await deployFixture();
    await fsm.connect(executor).toPending(ethers.ZeroHash);
    await expect(fsm.connect(other).cancel(ethers.ZeroHash)).to.be.revertedWithCustomError(fsm, 'Unauthorized');
    await expect(fsm.connect(admin).cancel(ethers.ZeroHash)).to.emit(fsm, 'StateTransition');
    expect(await fsm.state()).to.equal(5);
  });
});


