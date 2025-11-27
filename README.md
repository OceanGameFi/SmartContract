# Ocean GameFi Smart Contracts

Move smart contracts for Ocean GameFi - an ocean creature-themed GameFi platform on OneChain network.

## Overview

This project consists of three main smart contracts:

1. **MUTToken** - Fungible reward token (Marine Utility Token)
2. **CharacterNFT** - Ocean creature NFT collection
3. **RewardDistributor** - Weekly season reward distribution system

## Contract Details

### 1. MUTToken (`mut_token.move`)

A fungible token for rewarding players.

**Key Features:**
- Initial supply: 1,000,000 MUT
- Decimals: 6
- Admin-controlled minting/burning
- Emergency pause functionality
- Standard coin operations (transfer, split, join)

**Main Functions:**
- `mint(treasury_cap, amount, recipient)` - Mint new tokens (requires TreasuryCap)
- `burn(treasury_cap, coin)` - Burn tokens
- `transfer(coin, recipient)` - Transfer tokens
- `pause/unpause(admin_cap, pause_state)` - Emergency controls

### 2. CharacterNFT (`character_nft.move`)

NFT collection for ocean creatures that reach max level.

**Key Features:**
- Unique token IDs with auto-incrementing counter
- Metadata URI for off-chain attributes
- Display standard for marketplace compatibility
- Backend-only minting via MintCap
- Transfer and burn functionality

**Main Functions:**
- `mint_for_max_level(mint_cap, counter, recipient, metadata_uri, name, description)` - Mint NFT (backend only)
- `transfer_nft(nft, recipient)` - Transfer NFT to another address
- `burn(nft)` - Burn NFT

**NFT Structure:**
```move
OceanCreatureNFT {
    id: UID,
    token_id: u64,
    metadata_uri: String,
    name: String,
    description: String,
}
```

### 3. RewardDistributor (`reward_distributor.move`)

Weekly season reward distribution based on player performance.

**Key Features:**
- Fixed weekly reward pool (default: 10,000 MUT)
- Point-based proportional distribution
- Season tracking and history
- Emergency pause and withdrawal
- Admin-configurable pool amount

**Main Functions:**
- `deposit(pool, coin)` - Deposit MUT tokens into reward pool
- `distribute_rewards(admin_cap, pool, players, points)` - Distribute rewards
- `set_weekly_pool(admin_cap, pool, new_amount)` - Update weekly pool amount
- `pause/unpause(admin_cap, pool)` - Emergency controls

**Distribution Logic:**
```
For each player:
  reward = (player_points / total_points) * weekly_reward_pool
```

## Building

### Prerequisites

1. Install Rust: https://rustup.rs/
2. Build OneChain CLI binary:
```bash
cd ../onechain
cargo build --bin one_chain --release
```

3. Add to PATH (optional):
```bash
export PATH="$PATH:/path/to/onechain/target/release"
```

### Build Contracts

```bash
cd smart_contract
one_chain move build
```

Or using the OneChain binary directly:
```bash
../onechain/target/release/one_chain move build
```

## Testing

Run all tests:
```bash
one_chain move test
```

Run specific test module:
```bash
one_chain move test --filter mut_token_tests
one_chain move test --filter character_nft_tests
one_chain move test --filter reward_distributor_tests
```

### Test Coverage

All contracts include comprehensive unit tests covering:
- Initialization
- Normal operations
- Edge cases
- Error conditions (expected failures)
- Access control

## Deployment

### 1. Set up OneChain Client

```bash
one_chain client
```

Configure your network and wallet according to OneChain documentation.

**Available Networks:**
- **Devnet**: `https://rpc-devnet.onelabs.cc:443`
- **Testnet**: `https://rpc-testnet.onelabs.cc:443`
- **Local**: `http://127.0.0.1:9000`

### 2. Deploy Contracts

```bash
one_chain client publish --gas-budget 100000000
```

This will deploy all three modules and return:
- Package ID
- Object IDs for shared objects (NFTCounter, RewardPool, PauseState)
- Capability object IDs (TreasuryCap, AdminCap, MintCap)

**Note**: Gas is paid in **OCT** (OneChain's native token), not SUI.

### 3. Save Important Addresses

After deployment, save these addresses:
- **Package ID**: Your deployed package address
- **TreasuryCap**: For minting MUT tokens
- **MintCap**: For minting NFTs (give to backend)
- **AdminCap**: For admin operations (multiple caps created)
- **NFTCounter**: Shared object for NFT ID tracking
- **RewardPool**: Shared object for reward distribution
- **PauseState**: Shared object for MUT token pause state

## Integration Guide

### Backend Integration

#### 1. Mint NFT for Max Level Player

```typescript
// When a player reaches max level
const tx = new TransactionBlock();
tx.moveCall({
  target: `${PACKAGE_ID}::character_nft::mint_for_max_level`,
  arguments: [
    tx.object(MINT_CAP_ID),
    tx.object(NFT_COUNTER_ID),
    tx.pure(playerAddress),
    tx.pure(Array.from(new TextEncoder().encode(metadataUri))),
    tx.pure(Array.from(new TextEncoder().encode(name))),
    tx.pure(Array.from(new TextEncoder().encode(description))),
  ],
});
```

#### 2. Distribute Weekly Rewards

```typescript
// At end of season/week
const tx = new TransactionBlock();

// Prepare player data
const playerAddresses = ['0x123...', '0x456...'];
const playerPoints = [100, 200]; // Points earned in season

tx.moveCall({
  target: `${PACKAGE_ID}::reward_distributor::distribute_rewards`,
  arguments: [
    tx.object(ADMIN_CAP_ID),
    tx.object(REWARD_POOL_ID),
    tx.pure(playerAddresses),
    tx.pure(playerPoints),
  ],
});
```

#### 3. Deposit Rewards to Pool

```typescript
// Add tokens to reward pool (using OCT for gas)
const tx = new TransactionBlock();
const [coin] = tx.splitCoins(tx.gas, [tx.pure(amount)]);

tx.moveCall({
  target: `${PACKAGE_ID}::reward_distributor::deposit`,
  arguments: [
    tx.object(REWARD_POOL_ID),
    coin,
  ],
});
```

### Frontend Integration

**Note**: Connect to OneChain RPC endpoints, not standard Sui endpoints.

#### Query Player NFTs

```typescript
// Initialize client with OneChain RPC
const client = new SuiClient({
  url: 'https://rpc-devnet.onelabs.cc:443' // or testnet
});

const nfts = await client.getOwnedObjects({
  owner: playerAddress,
  filter: {
    StructType: `${PACKAGE_ID}::character_nft::OceanCreatureNFT`,
  },
  options: {
    showContent: true,
    showDisplay: true,
  },
});
```

#### Query MUT Balance

```typescript
const coins = await client.getCoins({
  owner: playerAddress,
  coinType: `${PACKAGE_ID}::mut_token::MUT_TOKEN`,
});

const totalBalance = coins.data.reduce(
  (sum, coin) => sum + BigInt(coin.balance),
  0n
);
```

#### Query OCT Balance (for gas)

```typescript
const octCoins = await client.getCoins({
  owner: playerAddress,
  coinType: '0x2::oct::OCT', // OneChain native token
});
```

#### Transfer NFT

```typescript
const tx = new TransactionBlock();
tx.moveCall({
  target: `${PACKAGE_ID}::character_nft::transfer_nft`,
  arguments: [
    tx.object(nftId),
    tx.pure(recipientAddress),
  ],
});
```

## Security Considerations

1. **Capability Protection**: All admin capabilities must be stored securely
2. **Backend Private Key**: MintCap holder controls NFT minting
3. **Treasury Protection**: TreasuryCap controls entire token supply
4. **Emergency Controls**: Use pause functions in case of detected issues
5. **Input Validation**: All array inputs are validated for length matching

## Event Tracking

All contracts emit events for off-chain indexing:

### MUTToken Events
- `MintEvent(amount, recipient)`
- `BurnEvent(amount)`
- `PauseEvent(is_paused)`

### CharacterNFT Events
- `MintEvent(token_id, recipient, metadata_uri)`
- `TransferEvent(token_id, from, to)`
- `BurnEvent(token_id, owner)`

### RewardDistributor Events
- `DistributionEvent(season_number, player, points, reward_amount)`
- `SeasonCompleteEvent(season_number, total_players, total_points, total_rewards)`
- `PoolUpdatedEvent(old_amount, new_amount)`
- `PauseEvent(is_paused)`
- `DepositEvent(amount, new_balance)`

## Support

For issues or questions:
- OneChain Documentation: https://docs.onelabs.cc
- OneChain Website: https://onelabs.cc
- OneChain Telegram: https://t.me/hello_onechain
- GitHub: https://github.com/one-chain-labs/onechain
- OneChain Devnet RPC: https://rpc-devnet.onelabs.cc:443
- OneChain Testnet RPC: https://rpc-testnet.onelabs.cc:443

## Important Notes

- This project is built for **OneChain network**, a Sui fork
- Use `one_chain` CLI, not `sui` CLI
- Gas token is **OCT**, not SUI
- Coin type: `0x2::oct::OCT`
- Connect to OneChain RPC endpoints, not standard Sui endpoints

## License

[Your License Here]
