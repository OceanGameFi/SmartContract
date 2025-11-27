#[test_only]
module smart_contract::character_nft_tests;

use one::test_scenario::{Self as ts, Scenario};
use smart_contract::character_nft::{Self, OceanCreatureNFT, MintCap, NFTCounter};
use std::string;

// Test addresses
const ADMIN: address = @0xAD;
const USER1: address = @0xA1;
const USER2: address = @0xA2;

#[test]
fun test_init() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize the NFT module
    {
        character_nft::init_for_testing(ts::ctx(&mut scenario));
    };

    // Check that MintCap was created
    ts::next_tx(&mut scenario, ADMIN);
    {
        assert!(ts::has_most_recent_for_sender<MintCap>(&scenario), 0);
    };

    ts::end(scenario);
}

#[test]
fun test_mint_nft() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize
    {
        character_nft::init_for_testing(ts::ctx(&mut scenario));
    };

    // Mint NFT to USER1
    ts::next_tx(&mut scenario, ADMIN);
    {
        let mint_cap = ts::take_from_sender<MintCap>(&scenario);
        let mut counter = ts::take_shared<NFTCounter>(&scenario);

        character_nft::mint_for_max_level(
            &mint_cap,
            &mut counter,
            USER1,
            b"https://oceangamefi.io/metadata/1.json",
            b"Ocean Warrior #1",
            b"A powerful ocean creature that reached max level",
            ts::ctx(&mut scenario)
        );

        assert!(character_nft::next_token_id(&counter) == 2, 0); // Should increment to 2

        ts::return_to_sender(&scenario, mint_cap);
        ts::return_shared(counter);
    };

    // Verify USER1 received NFT
    ts::next_tx(&mut scenario, USER1);
    {
        let nft = ts::take_from_sender<OceanCreatureNFT>(&scenario);

        assert!(character_nft::token_id(&nft) == 1, 1);
        assert!(character_nft::name(&nft) == string::utf8(b"Ocean Warrior #1"), 2);
        assert!(
            character_nft::metadata_uri(&nft) == string::utf8(b"https://oceangamefi.io/metadata/1.json"),
            3
        );

        ts::return_to_sender(&scenario, nft);
    };

    ts::end(scenario);
}

#[test]
fun test_mint_multiple_nfts() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize
    {
        character_nft::init_for_testing(ts::ctx(&mut scenario));
    };

    // Mint multiple NFTs
    ts::next_tx(&mut scenario, ADMIN);
    {
        let mint_cap = ts::take_from_sender<MintCap>(&scenario);
        let mut counter = ts::take_shared<NFTCounter>(&scenario);

        // Mint NFT 1
        character_nft::mint_for_max_level(
            &mint_cap,
            &mut counter,
            USER1,
            b"https://oceangamefi.io/metadata/1.json",
            b"Ocean Warrior #1",
            b"First creature",
            ts::ctx(&mut scenario)
        );

        // Mint NFT 2
        character_nft::mint_for_max_level(
            &mint_cap,
            &mut counter,
            USER2,
            b"https://oceangamefi.io/metadata/2.json",
            b"Ocean Warrior #2",
            b"Second creature",
            ts::ctx(&mut scenario)
        );

        assert!(character_nft::next_token_id(&counter) == 3, 0);

        ts::return_to_sender(&scenario, mint_cap);
        ts::return_shared(counter);
    };

    // Verify USER1 has NFT with token_id 1
    ts::next_tx(&mut scenario, USER1);
    {
        let nft = ts::take_from_sender<OceanCreatureNFT>(&scenario);
        assert!(character_nft::token_id(&nft) == 1, 1);
        ts::return_to_sender(&scenario, nft);
    };

    // Verify USER2 has NFT with token_id 2
    ts::next_tx(&mut scenario, USER2);
    {
        let nft = ts::take_from_sender<OceanCreatureNFT>(&scenario);
        assert!(character_nft::token_id(&nft) == 2, 2);
        ts::return_to_sender(&scenario, nft);
    };

    ts::end(scenario);
}

#[test]
fun test_transfer_nft() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize and mint
    {
        character_nft::init_for_testing(ts::ctx(&mut scenario));
    };

    ts::next_tx(&mut scenario, ADMIN);
    {
        let mint_cap = ts::take_from_sender<MintCap>(&scenario);
        let mut counter = ts::take_shared<NFTCounter>(&scenario);

        character_nft::mint_for_max_level(
            &mint_cap,
            &mut counter,
            USER1,
            b"https://oceangamefi.io/metadata/1.json",
            b"Ocean Warrior #1",
            b"A creature",
            ts::ctx(&mut scenario)
        );

        ts::return_to_sender(&scenario, mint_cap);
        ts::return_shared(counter);
    };

    // Transfer from USER1 to USER2
    ts::next_tx(&mut scenario, USER1);
    {
        let nft = ts::take_from_sender<OceanCreatureNFT>(&scenario);
        character_nft::transfer_nft(nft, USER2, ts::ctx(&mut scenario));
    };

    // Verify USER2 now owns the NFT
    ts::next_tx(&mut scenario, USER2);
    {
        let nft = ts::take_from_sender<OceanCreatureNFT>(&scenario);
        assert!(character_nft::token_id(&nft) == 1, 0);
        ts::return_to_sender(&scenario, nft);
    };

    ts::end(scenario);
}

#[test]
fun test_burn_nft() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize and mint
    {
        character_nft::init_for_testing(ts::ctx(&mut scenario));
    };

    ts::next_tx(&mut scenario, ADMIN);
    {
        let mint_cap = ts::take_from_sender<MintCap>(&scenario);
        let mut counter = ts::take_shared<NFTCounter>(&scenario);

        character_nft::mint_for_max_level(
            &mint_cap,
            &mut counter,
            USER1,
            b"https://oceangamefi.io/metadata/1.json",
            b"Ocean Warrior #1",
            b"A creature",
            ts::ctx(&mut scenario)
        );

        ts::return_to_sender(&scenario, mint_cap);
        ts::return_shared(counter);
    };

    // Burn the NFT
    ts::next_tx(&mut scenario, USER1);
    {
        let nft = ts::take_from_sender<OceanCreatureNFT>(&scenario);
        character_nft::burn(nft, ts::ctx(&mut scenario));
    };

    // Verify NFT no longer exists
    ts::next_tx(&mut scenario, USER1);
    {
        assert!(!ts::has_most_recent_for_sender<OceanCreatureNFT>(&scenario), 0);
    };

    ts::end(scenario);
}

#[test]
#[expected_failure(abort_code = character_nft::EInvalidMetadata)]
fun test_mint_with_empty_metadata() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize
    {
        character_nft::init_for_testing(ts::ctx(&mut scenario));
    };

    // Try to mint with empty metadata (should fail)
    ts::next_tx(&mut scenario, ADMIN);
    {
        let mint_cap = ts::take_from_sender<MintCap>(&scenario);
        let mut counter = ts::take_shared<NFTCounter>(&scenario);

        character_nft::mint_for_max_level(
            &mint_cap,
            &mut counter,
            USER1,
            b"", // Empty metadata
            b"Name",
            b"Description",
            ts::ctx(&mut scenario)
        );

        ts::return_to_sender(&scenario, mint_cap);
        ts::return_shared(counter);
    };

    ts::end(scenario);
}
