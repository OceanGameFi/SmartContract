/**
 * Ocean GameFi Backend Integration Examples
 *
 * This file demonstrates how to interact with the smart contracts
 * from a TypeScript/JavaScript backend.
 *
 * IMPORTANT: This is for OneChain network (a Sui fork), not standard Sui!
 * - Connect to OneChain RPC endpoints
 * - Gas token is OCT (not SUI)
 * - Use standard Sui SDK but with OneChain RPC URLs
 */

import { TransactionBlock } from '@mysten/sui.js/transactions';
import { SuiClient } from '@mysten/sui.js/client';
import { Ed25519Keypair } from '@mysten/sui.js/keypairs/ed25519';

// ===== Configuration =====

const CONFIG = {
  // Replace with your deployed package ID
  PACKAGE_ID: '0x...',

  // Object IDs from deployment
  MINT_CAP_ID: '0x...',
  NFT_COUNTER_ID: '0x...',
  REWARD_POOL_ID: '0x...',
  ADMIN_CAP_ID: '0x...',
  TREASURY_CAP_ID: '0x...',

  // Network RPC URL (OneChain - NOT standard Sui!)
  RPC_URL: 'https://rpc-devnet.onelabs.cc:443', // or 'https://rpc-testnet.onelabs.cc:443'
};

// Initialize SuiClient with OneChain RPC endpoint
// Note: Uses standard Sui SDK but connects to OneChain network
const client = new SuiClient({ url: CONFIG.RPC_URL });

// ===== Example 1: Mint NFT for Max Level Player =====

async function mintNFTForMaxLevelPlayer(
  signerKeypair: Ed25519Keypair,
  playerAddress: string,
  creatureName: string,
  metadataUri: string
) {
  console.log(`Minting NFT for player ${playerAddress}...`);

  const tx = new TransactionBlock();

  // Convert strings to bytes
  const metadataUriBytes = Array.from(new TextEncoder().encode(metadataUri));
  const nameBytes = Array.from(
    new TextEncoder().encode(creatureName)
  );
  const descriptionBytes = Array.from(
    new TextEncoder().encode(
      `${creatureName} - A powerful ocean creature that reached max level`
    )
  );

  tx.moveCall({
    target: `${CONFIG.PACKAGE_ID}::character_nft::mint_for_max_level`,
    arguments: [
      tx.object(CONFIG.MINT_CAP_ID),
      tx.object(CONFIG.NFT_COUNTER_ID),
      tx.pure(playerAddress),
      tx.pure(metadataUriBytes, 'vector<u8>'),
      tx.pure(nameBytes, 'vector<u8>'),
      tx.pure(descriptionBytes, 'vector<u8>'),
    ],
  });

  try {
    const result = await client.signAndExecuteTransactionBlock({
      signer: signerKeypair,
      transactionBlock: tx,
      options: {
        showEffects: true,
        showEvents: true,
        showObjectChanges: true,
      },
    });

    console.log('NFT Minted!');
    console.log('Digest:', result.digest);

    // Find the minted NFT object
    const nftObject = result.objectChanges?.find(
      (change) =>
        change.type === 'created' &&
        change.objectType.includes('OceanCreatureNFT')
    );

    if (nftObject && nftObject.type === 'created') {
      console.log('NFT ID:', nftObject.objectId);
    }

    // Find mint event
    const mintEvent = result.events?.find((event) =>
      event.type.includes('MintEvent')
    );

    if (mintEvent) {
      console.log('Mint Event:', mintEvent.parsedJson);
    }

    return result;
  } catch (error) {
    console.error('Error minting NFT:', error);
    throw error;
  }
}

// ===== Example 2: Distribute Weekly Rewards =====

interface PlayerReward {
  address: string;
  points: number;
}

async function distributeWeeklyRewards(
  signerKeypair: Ed25519Keypair,
  players: PlayerReward[]
) {
  console.log(`Distributing rewards to ${players.length} players...`);

  const tx = new TransactionBlock();

  // Prepare arrays
  const playerAddresses = players.map((p) => p.address);
  const playerPoints = players.map((p) => p.points);

  // Calculate totals for logging
  const totalPoints = playerPoints.reduce((sum, p) => sum + p, 0);

  console.log('Distribution details:');
  players.forEach((p, i) => {
    const percentage = ((p.points / totalPoints) * 100).toFixed(2);
    console.log(`  ${i + 1}. ${p.address}: ${p.points} points (${percentage}%)`);
  });

  tx.moveCall({
    target: `${CONFIG.PACKAGE_ID}::reward_distributor::distribute_rewards`,
    arguments: [
      tx.object(CONFIG.ADMIN_CAP_ID),
      tx.object(CONFIG.REWARD_POOL_ID),
      tx.pure(playerAddresses, 'vector<address>'),
      tx.pure(playerPoints, 'vector<u64>'),
    ],
  });

  try {
    const result = await client.signAndExecuteTransactionBlock({
      signer: signerKeypair,
      transactionBlock: tx,
      options: {
        showEffects: true,
        showEvents: true,
      },
    });

    console.log('Rewards Distributed!');
    console.log('Digest:', result.digest);

    // Log distribution events
    const distributionEvents = result.events?.filter((event) =>
      event.type.includes('DistributionEvent')
    );

    if (distributionEvents) {
      console.log('\nDistribution details:');
      distributionEvents.forEach((event) => {
        const data = event.parsedJson as any;
        console.log(
          `  Player: ${data.player}, Points: ${data.points}, Reward: ${
            data.reward_amount / 1_000_000
          } MUT`
        );
      });
    }

    // Log season complete event
    const seasonEvent = result.events?.find((event) =>
      event.type.includes('SeasonCompleteEvent')
    );

    if (seasonEvent) {
      const data = seasonEvent.parsedJson as any;
      console.log('\nSeason Complete:');
      console.log(`  Season: ${data.season_number}`);
      console.log(`  Total Players: ${data.total_players}`);
      console.log(`  Total Points: ${data.total_points}`);
      console.log(`  Total Rewards: ${data.total_rewards / 1_000_000} MUT`);
    }

    return result;
  } catch (error) {
    console.error('Error distributing rewards:', error);
    throw error;
  }
}

// ===== Example 3: Mint MUT Tokens to Reward Pool =====

async function mintTokensToRewardPool(
  signerKeypair: Ed25519Keypair,
  amount: number // Amount in MUT (will be multiplied by 10^6)
) {
  console.log(`Minting ${amount} MUT tokens to reward pool...`);

  const tx = new TransactionBlock();

  // Convert to smallest unit (6 decimals)
  const amountWithDecimals = amount * 1_000_000;

  // Step 1: Mint tokens
  const [coin] = tx.moveCall({
    target: `${CONFIG.PACKAGE_ID}::mut_token::mint`,
    arguments: [
      tx.object(CONFIG.TREASURY_CAP_ID),
      tx.pure(amountWithDecimals, 'u64'),
      tx.pure(await signerKeypair.getPublicKey().toSuiAddress()), // Mint to self first
    ],
    typeArguments: [],
  });

  // Step 2: Deposit to reward pool
  tx.moveCall({
    target: `${CONFIG.PACKAGE_ID}::reward_distributor::deposit`,
    arguments: [tx.object(CONFIG.REWARD_POOL_ID), coin],
  });

  try {
    const result = await client.signAndExecuteTransactionBlock({
      signer: signerKeypair,
      transactionBlock: tx,
      options: {
        showEffects: true,
        showEvents: true,
      },
    });

    console.log('Tokens minted and deposited!');
    console.log('Digest:', result.digest);

    return result;
  } catch (error) {
    console.error('Error minting tokens:', error);
    throw error;
  }
}

// ===== Example 4: Query Player NFTs =====

async function getPlayerNFTs(playerAddress: string) {
  console.log(`Fetching NFTs for player ${playerAddress}...`);

  try {
    const nfts = await client.getOwnedObjects({
      owner: playerAddress,
      filter: {
        StructType: `${CONFIG.PACKAGE_ID}::character_nft::OceanCreatureNFT`,
      },
      options: {
        showContent: true,
        showDisplay: true,
        showType: true,
      },
    });

    console.log(`Found ${nfts.data.length} NFTs`);

    const nftDetails = nfts.data.map((nft) => {
      const content = nft.data?.content;
      if (content && content.dataType === 'moveObject') {
        const fields = content.fields as any;
        return {
          objectId: nft.data?.objectId,
          tokenId: fields.token_id,
          name: fields.name,
          description: fields.description,
          metadataUri: fields.metadata_uri,
        };
      }
      return null;
    }).filter(Boolean);

    return nftDetails;
  } catch (error) {
    console.error('Error fetching NFTs:', error);
    throw error;
  }
}

// ===== Example 5: Query MUT Token Balance =====

async function getPlayerMUTBalance(playerAddress: string): Promise<number> {
  console.log(`Fetching MUT balance for ${playerAddress}...`);

  try {
    const coins = await client.getCoins({
      owner: playerAddress,
      coinType: `${CONFIG.PACKAGE_ID}::mut_token::MUT_TOKEN`,
    });

    const totalBalance = coins.data.reduce(
      (sum, coin) => sum + BigInt(coin.balance),
      0n
    );

    // Convert from smallest unit to MUT
    const balanceInMUT = Number(totalBalance) / 1_000_000;

    console.log(`Balance: ${balanceInMUT} MUT`);

    return balanceInMUT;
  } catch (error) {
    console.error('Error fetching balance:', error);
    throw error;
  }
}

// ===== Example 6: Query Reward Pool State =====

async function getRewardPoolState() {
  console.log('Fetching reward pool state...');

  try {
    const poolObject = await client.getObject({
      id: CONFIG.REWARD_POOL_ID,
      options: {
        showContent: true,
      },
    });

    if (poolObject.data?.content && poolObject.data.content.dataType === 'moveObject') {
      const fields = poolObject.data.content.fields as any;

      const poolState = {
        seasonNumber: fields.season_number,
        weeklyRewardPool: Number(fields.weekly_reward_pool) / 1_000_000,
        distributionCount: fields.distribution_count,
        isPaused: fields.is_paused,
        balance: Number(fields.balance) / 1_000_000,
      };

      console.log('Pool State:', poolState);
      return poolState;
    }
  } catch (error) {
    console.error('Error fetching pool state:', error);
    throw error;
  }
}

// ===== Example 7: Update Weekly Pool Amount =====

async function updateWeeklyPoolAmount(
  signerKeypair: Ed25519Keypair,
  newAmount: number // Amount in MUT
) {
  console.log(`Updating weekly pool amount to ${newAmount} MUT...`);

  const tx = new TransactionBlock();

  const amountWithDecimals = newAmount * 1_000_000;

  tx.moveCall({
    target: `${CONFIG.PACKAGE_ID}::reward_distributor::set_weekly_pool`,
    arguments: [
      tx.object(CONFIG.ADMIN_CAP_ID),
      tx.object(CONFIG.REWARD_POOL_ID),
      tx.pure(amountWithDecimals, 'u64'),
    ],
  });

  try {
    const result = await client.signAndExecuteTransactionBlock({
      signer: signerKeypair,
      transactionBlock: tx,
      options: {
        showEffects: true,
        showEvents: true,
      },
    });

    console.log('Weekly pool amount updated!');
    console.log('Digest:', result.digest);

    return result;
  } catch (error) {
    console.error('Error updating pool amount:', error);
    throw error;
  }
}

// ===== Main Example Usage =====

async function main() {
  // Load your keypair (replace with actual key management)
  // NEVER hardcode private keys in production!
  const privateKey = process.env.ADMIN_PRIVATE_KEY!;
  const keypair = Ed25519Keypair.fromSecretKey(
    Buffer.from(privateKey, 'base64')
  );

  console.log('=== OneChain GameFi Integration Examples ===\n');
  console.log('Network:', CONFIG.RPC_URL);
  console.log('Gas Token: OCT (0x2::oct::OCT)\n');

  // Example 1: Mint NFT
  await mintNFTForMaxLevelPlayer(
    keypair,
    '0x742d35cc6634c0532925a3b844bc9c7eb6fb05cd28aeb43f19dc0d53f2a2c76c',
    'Ocean Warrior #1',
    'https://oceangamefi.io/metadata/1.json'
  );

  // Example 2: Distribute rewards (gas paid in OCT)
  await distributeWeeklyRewards(keypair, [
    { address: '0x742d35cc6634c0532925a3b844bc9c7eb6fb05cd28aeb43f19dc0d53f2a2c76c', points: 100 },
    { address: '0x567...', points: 200 },
    { address: '0x890...', points: 300 },
  ]);

  // Example 3: Query player data
  const nfts = await getPlayerNFTs('0x742d35cc6634c0532925a3b844bc9c7eb6fb05cd28aeb43f19dc0d53f2a2c76c');
  console.log('Player NFTs:', nfts);

  const balance = await getPlayerMUTBalance('0x742d35cc6634c0532925a3b844bc9c7eb6fb05cd28aeb43f19dc0d53f2a2c76c');
  console.log('Player MUT Balance:', balance);

  // Example 4: Check pool state
  await getRewardPoolState();
}

// Run if this is the main module
if (require.main === module) {
  main().catch(console.error);
}

// Export functions for use in other modules
export {
  mintNFTForMaxLevelPlayer,
  distributeWeeklyRewards,
  mintTokensToRewardPool,
  getPlayerNFTs,
  getPlayerMUTBalance,
  getRewardPoolState,
  updateWeeklyPoolAmount,
};
