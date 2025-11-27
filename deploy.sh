#!/bin/bash

# Ocean GameFi Deployment Script
# This script helps deploy and setup the Ocean GameFi smart contracts

set -e

echo "==================================="
echo "Ocean GameFi Smart Contract Deployment"
echo "==================================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if one_chain CLI is available
if ! command -v one_chain &> /dev/null; then
    echo -e "${RED}Error: 'one_chain' CLI not found${NC}"
    echo "Please install the OneChain CLI binary or add it to your PATH"
    echo ""
    echo "Build from onechain repository:"
    echo "  cd ../onechain"
    echo "  cargo build --release --bin one_chain"
    echo "  export PATH=\"\$PATH:\$(pwd)/target/release\""
    exit 1
fi

echo -e "${GREEN}✓ one_chain CLI found${NC}"
echo ""

# Step 1: Build contracts
echo "Step 1: Building contracts..."
one_chain move build
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Build successful${NC}"
else
    echo -e "${RED}✗ Build failed${NC}"
    exit 1
fi
echo ""

# Step 2: Run tests
echo "Step 2: Running tests..."
one_chain move test
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ All tests passed${NC}"
else
    echo -e "${YELLOW}⚠ Some tests failed. Continue anyway? (y/n)${NC}"
    read -r response
    if [[ ! "$response" =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi
echo ""

# Step 3: Check active environment
echo "Step 3: Checking active environment..."
ACTIVE_ENV=$(one_chain client active-env 2>/dev/null || echo "none")
echo "Active environment: $ACTIVE_ENV"

if [ "$ACTIVE_ENV" == "none" ]; then
    echo -e "${RED}No active environment set${NC}"
    echo "Please configure OneChain client first:"
    echo "  one_chain client"
    exit 1
fi
echo ""

# Step 4: Check active address
ACTIVE_ADDRESS=$(one_chain client active-address 2>/dev/null || echo "none")
echo "Active address: $ACTIVE_ADDRESS"
echo ""

# Step 5: Confirm deployment
echo -e "${YELLOW}Ready to deploy to: $ACTIVE_ENV${NC}"
echo -e "${YELLOW}Using address: $ACTIVE_ADDRESS${NC}"
echo ""
echo "This will:"
echo "  1. Deploy MUTToken (Marine Utility Token)"
echo "  2. Deploy CharacterNFT (Ocean Creature NFTs)"
echo "  3. Deploy RewardDistributor (Weekly rewards)"
echo ""
echo "Note: Gas will be paid in OCT (OneChain's native token)"
echo ""
echo "Continue with deployment? (y/n)"
read -r response
if [[ ! "$response" =~ ^[Yy]$ ]]; then
    echo "Deployment cancelled"
    exit 0
fi
echo ""

# Step 6: Deploy
echo "Step 6: Deploying contracts to OneChain..."
echo "This may take a few moments..."
echo ""

DEPLOY_OUTPUT=$(one_chain client publish --gas-budget 500000000 --json 2>&1)
DEPLOY_STATUS=$?

if [ $DEPLOY_STATUS -eq 0 ]; then
    echo -e "${GREEN}✓ Deployment successful!${NC}"
    echo ""

    # Parse and display important information
    PACKAGE_ID=$(echo "$DEPLOY_OUTPUT" | jq -r '.objectChanges[] | select(.type == "published") | .packageId')

    echo "==================================="
    echo "DEPLOYMENT SUMMARY"
    echo "==================================="
    echo ""
    echo "Package ID: $PACKAGE_ID"
    echo ""

    # Save deployment info
    DEPLOY_INFO_FILE="deployment_info.json"
    echo "$DEPLOY_OUTPUT" > "$DEPLOY_INFO_FILE"
    echo "Full deployment details saved to: $DEPLOY_INFO_FILE"
    echo ""

    # Extract important object IDs
    echo "Important Object IDs:"
    echo "-------------------"

    # TreasuryCap for MUT_TOKEN
    TREASURY_CAP=$(echo "$DEPLOY_OUTPUT" | jq -r '.objectChanges[] | select(.objectType | contains("TreasuryCap")) | .objectId' | head -1)
    if [ ! -z "$TREASURY_CAP" ] && [ "$TREASURY_CAP" != "null" ]; then
        echo "TreasuryCap (MUT Token): $TREASURY_CAP"
    fi

    # MintCap for CharacterNFT
    MINT_CAP=$(echo "$DEPLOY_OUTPUT" | jq -r '.objectChanges[] | select(.objectType | contains("MintCap")) | .objectId' | head -1)
    if [ ! -z "$MINT_CAP" ] && [ "$MINT_CAP" != "null" ]; then
        echo "MintCap (NFT Minting): $MINT_CAP"
    fi

    # AdminCaps
    echo ""
    echo "AdminCap Objects:"
    echo "$DEPLOY_OUTPUT" | jq -r '.objectChanges[] | select(.objectType | contains("AdminCap")) | "  - \(.objectId) (\(.objectType))"'

    # Shared Objects
    echo ""
    echo "Shared Objects:"
    echo "$DEPLOY_OUTPUT" | jq -r '.objectChanges[] | select(.type == "created" and .owner.Shared != null) | "  - \(.objectType | split("::") | .[-1]): \(.objectId)"'

    echo ""
    echo "==================================="
    echo "NEXT STEPS"
    echo "==================================="
    echo ""
    echo "1. Save the object IDs above - you'll need them for integration"
    echo ""
    echo "2. Fund the RewardDistributor pool with MUT tokens:"
    echo "   one_chain client call \\"
    echo "     --package $PACKAGE_ID \\"
    echo "     --module reward_distributor \\"
    echo "     --function deposit \\"
    echo "     --args <REWARD_POOL_ID> <MUT_COIN_ID>"
    echo ""
    echo "3. Give MintCap to your backend for NFT minting"
    echo ""
    echo "4. Keep TreasuryCap secure for token minting"
    echo ""
    echo "5. Update your .env file with:"
    echo "   PACKAGE_ID=$PACKAGE_ID"
    echo "   TREASURY_CAP_ID=$TREASURY_CAP"
    echo "   MINT_CAP_ID=$MINT_CAP"
    echo "   ONECHAIN_RPC_URL=https://rpc-devnet.onelabs.cc:443"
    echo ""
    echo "6. Remember: Gas is paid in OCT (0x2::oct::OCT), not SUI"
    echo ""

else
    echo -e "${RED}✗ Deployment failed${NC}"
    echo ""
    echo "Error details:"
    echo "$DEPLOY_OUTPUT"
    exit 1
fi
