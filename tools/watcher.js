/* eslint-disable no-console */
require('dotenv').config();
const { ethers } = require('ethers');

async function main() {
  const rpc = process.env.SEPOLIA_RPC_URL || 'http://127.0.0.1:8545';
  const address = process.env.FSM_ADDRESS;
  if (!address) throw new Error('Set FSM_ADDRESS in env');
  const provider = new ethers.providers.JsonRpcProvider(rpc);
  const abi = [
    "event StateTransition(uint8 indexed from, uint8 indexed to, address indexed triggeredBy, uint256 timestamp, bytes32 metadataHash)"
  ];
  const contract = new ethers.Contract(address, abi, provider);
  contract.on('StateTransition', (from, to, by, ts, meta) => {
    const entry = { from: Number(from), to: Number(to), by, ts: Number(ts), meta };
    console.log('StateTransition:', entry);
  });
  console.log('Watching StateTransition events on', address);
}

main().catch(console.error);


