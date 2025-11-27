#[test_only]
module smart_contract::mut_token_tests;

use one::test_scenario::{Self as ts, Scenario};
use one::coin::{Self, TreasuryCap};
use smart_contract::mut_token::{Self, MUT_TOKEN, AdminCap, PauseState};

// Test addresses
const ADMIN: address = @0xAD;
const USER1: address = @0xA1;
const USER2: address = @0xA2;

#[test]
fun test_init() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize the token
    {
        mut_token::init_for_testing(ts::ctx(&mut scenario));
    };

    // Check that TreasuryCap and AdminCap were created
    ts::next_tx(&mut scenario, ADMIN);
    {
        assert!(ts::has_most_recent_for_sender<TreasuryCap<MUT_TOKEN>>(&scenario), 0);
        assert!(ts::has_most_recent_for_sender<AdminCap>(&scenario), 1);
    };

    ts::end(scenario);
}

#[test]
fun test_mint_tokens() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize
    {
        mut_token::init_for_testing(ts::ctx(&mut scenario));
    };

    // Mint tokens to USER1
    ts::next_tx(&mut scenario, ADMIN);
    {
        let mut treasury_cap = ts::take_from_sender<TreasuryCap<MUT_TOKEN>>(&scenario);

        mut_token::mint(
            &mut treasury_cap,
            1000_000_000, // 1000 MUT with 6 decimals
            USER1,
            ts::ctx(&mut scenario)
        );

        ts::return_to_sender(&scenario, treasury_cap);
    };

    // Verify USER1 received tokens
    ts::next_tx(&mut scenario, USER1);
    {
        let coin = ts::take_from_sender<coin::Coin<MUT_TOKEN>>(&scenario);
        assert!(coin::value(&coin) == 1000_000_000, 0);
        ts::return_to_sender(&scenario, coin);
    };

    ts::end(scenario);
}

#[test]
fun test_burn_tokens() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize and mint
    {
        mut_token::init_for_testing(ts::ctx(&mut scenario));
    };

    ts::next_tx(&mut scenario, ADMIN);
    {
        let mut treasury_cap = ts::take_from_sender<TreasuryCap<MUT_TOKEN>>(&scenario);
        mut_token::mint(&mut treasury_cap, 1000_000_000, USER1, ts::ctx(&mut scenario));
        ts::return_to_sender(&scenario, treasury_cap);
    };

    // Burn tokens
    ts::next_tx(&mut scenario, ADMIN);
    {
        let mut treasury_cap = ts::take_from_sender<TreasuryCap<MUT_TOKEN>>(&scenario);

        // Take coin from USER1 for burning
        ts::next_tx(&mut scenario, USER1);
        let coin = ts::take_from_sender<coin::Coin<MUT_TOKEN>>(&scenario);

        mut_token::burn(&mut treasury_cap, coin);
        ts::return_to_sender(&scenario, treasury_cap);
    };

    ts::end(scenario);
}

#[test]
fun test_pause_unpause() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize
    {
        mut_token::init_for_testing(ts::ctx(&mut scenario));
    };

    // Pause
    ts::next_tx(&mut scenario, ADMIN);
    {
        let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
        let mut pause_state = ts::take_shared<PauseState>(&scenario);

        mut_token::pause(&admin_cap, &mut pause_state);
        assert!(mut_token::is_paused(&pause_state), 0);

        ts::return_to_sender(&scenario, admin_cap);
        ts::return_shared(pause_state);
    };

    // Unpause
    ts::next_tx(&mut scenario, ADMIN);
    {
        let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
        let mut pause_state = ts::take_shared<PauseState>(&scenario);

        mut_token::unpause(&admin_cap, &mut pause_state);
        assert!(!mut_token::is_paused(&pause_state), 1);

        ts::return_to_sender(&scenario, admin_cap);
        ts::return_shared(pause_state);
    };

    ts::end(scenario);
}

#[test]
fun test_split_and_join() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize and mint
    {
        mut_token::init_for_testing(ts::ctx(&mut scenario));
    };

    ts::next_tx(&mut scenario, ADMIN);
    {
        let mut treasury_cap = ts::take_from_sender<TreasuryCap<MUT_TOKEN>>(&scenario);
        mut_token::mint(&mut treasury_cap, 1000_000_000, USER1, ts::ctx(&mut scenario));
        ts::return_to_sender(&scenario, treasury_cap);
    };

    // Split coin
    ts::next_tx(&mut scenario, USER1);
    {
        let mut coin = ts::take_from_sender<coin::Coin<MUT_TOKEN>>(&scenario);
        let split_coin = mut_token::split(&mut coin, 300_000_000, ts::ctx(&mut scenario));

        assert!(mut_token::value(&coin) == 700_000_000, 0);
        assert!(mut_token::value(&split_coin) == 300_000_000, 1);

        // Join them back
        mut_token::join(&mut coin, split_coin);
        assert!(mut_token::value(&coin) == 1000_000_000, 2);

        ts::return_to_sender(&scenario, coin);
    };

    ts::end(scenario);
}
