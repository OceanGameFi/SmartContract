#[test_only]
module smart_contract::reward_distributor_tests;

use one::test_scenario::{Self as ts, Scenario};
use one::coin::{Self, TreasuryCap, Coin};
use smart_contract::reward_distributor::{Self, AdminCap, RewardPool};
use smart_contract::mut_token::{Self, MUT_TOKEN};

// Test addresses
const ADMIN: address = @0xAD;
const PLAYER1: address = @0xP1;
const PLAYER2: address = @0xP2;
const PLAYER3: address = @0xP3;

#[test]
fun test_init() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize distributor
    {
        reward_distributor::init_for_testing(ts::ctx(&mut scenario));
    };

    // Check AdminCap was created
    ts::next_tx(&mut scenario, ADMIN);
    {
        assert!(ts::has_most_recent_for_sender<AdminCap>(&scenario), 0);
    };

    // Check RewardPool state
    ts::next_tx(&mut scenario, ADMIN);
    {
        let pool = ts::take_shared<RewardPool>(&scenario);

        assert!(reward_distributor::current_season(&pool) == 1, 1);
        assert!(reward_distributor::weekly_pool_amount(&pool) == 10_000_000_000, 2); // 10k MUT
        assert!(reward_distributor::distribution_count(&pool) == 0, 3);
        assert!(!reward_distributor::is_paused(&pool), 4);

        ts::return_shared(pool);
    };

    ts::end(scenario);
}

#[test]
fun test_deposit_tokens() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize both modules
    {
        mut_token::init_for_testing(ts::ctx(&mut scenario));
        reward_distributor::init_for_testing(ts::ctx(&mut scenario));
    };

    // Mint tokens and deposit
    ts::next_tx(&mut scenario, ADMIN);
    {
        let mut treasury_cap = ts::take_from_sender<TreasuryCap<MUT_TOKEN>>(&scenario);
        let mut pool = ts::take_shared<RewardPool>(&scenario);

        // Mint 100k MUT
        mut_token::mint(&mut treasury_cap, 100_000_000_000, ADMIN, ts::ctx(&mut scenario));

        ts::return_to_sender(&scenario, treasury_cap);
        ts::return_shared(pool);
    };

    // Deposit to pool
    ts::next_tx(&mut scenario, ADMIN);
    {
        let coin = ts::take_from_sender<Coin<MUT_TOKEN>>(&scenario);
        let mut pool = ts::take_shared<RewardPool>(&scenario);

        reward_distributor::deposit(&mut pool, coin);

        assert!(reward_distributor::pool_balance(&pool) == 100_000_000_000, 0);

        ts::return_shared(pool);
    };

    ts::end(scenario);
}

#[test]
fun test_distribute_rewards() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize both modules
    {
        mut_token::init_for_testing(ts::ctx(&mut scenario));
        reward_distributor::init_for_testing(ts::ctx(&mut scenario));
    };

    // Mint and deposit tokens to pool
    ts::next_tx(&mut scenario, ADMIN);
    {
        let mut treasury_cap = ts::take_from_sender<TreasuryCap<MUT_TOKEN>>(&scenario);
        mut_token::mint(&mut treasury_cap, 100_000_000_000, ADMIN, ts::ctx(&mut scenario));
        ts::return_to_sender(&scenario, treasury_cap);
    };

    ts::next_tx(&mut scenario, ADMIN);
    {
        let coin = ts::take_from_sender<Coin<MUT_TOKEN>>(&scenario);
        let mut pool = ts::take_shared<RewardPool>(&scenario);
        reward_distributor::deposit(&mut pool, coin);
        ts::return_shared(pool);
    };

    // Distribute rewards
    ts::next_tx(&mut scenario, ADMIN);
    {
        let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
        let mut pool = ts::take_shared<RewardPool>(&scenario);

        let players = vector[PLAYER1, PLAYER2, PLAYER3];
        let points = vector[100, 200, 300]; // Total 600 points

        reward_distributor::distribute_rewards(
            &admin_cap,
            &mut pool,
            players,
            points,
            ts::ctx(&mut scenario)
        );

        // Season should increment
        assert!(reward_distributor::current_season(&pool) == 2, 0);
        assert!(reward_distributor::distribution_count(&pool) == 1, 1);

        ts::return_to_sender(&scenario, admin_cap);
        ts::return_shared(pool);
    };

    // Verify PLAYER1 received correct amount (100/600 * 10000 = 1666.666... MUT)
    ts::next_tx(&mut scenario, PLAYER1);
    {
        let coin = ts::take_from_sender<Coin<MUT_TOKEN>>(&scenario);
        let amount = coin::value(&coin);
        // 100/600 * 10_000_000_000 = 1_666_666_666
        assert!(amount == 1_666_666_666, 2);
        ts::return_to_sender(&scenario, coin);
    };

    // Verify PLAYER2 received correct amount (200/600 * 10000 = 3333.333... MUT)
    ts::next_tx(&mut scenario, PLAYER2);
    {
        let coin = ts::take_from_sender<Coin<MUT_TOKEN>>(&scenario);
        let amount = coin::value(&coin);
        // 200/600 * 10_000_000_000 = 3_333_333_333
        assert!(amount == 3_333_333_333, 3);
        ts::return_to_sender(&scenario, coin);
    };

    // Verify PLAYER3 received correct amount (300/600 * 10000 = 5000 MUT)
    ts::next_tx(&mut scenario, PLAYER3);
    {
        let coin = ts::take_from_sender<Coin<MUT_TOKEN>>(&scenario);
        let amount = coin::value(&coin);
        // 300/600 * 10_000_000_000 = 5_000_000_000
        assert!(amount == 5_000_000_000, 4);
        ts::return_to_sender(&scenario, coin);
    };

    ts::end(scenario);
}

#[test]
fun test_set_weekly_pool() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize
    {
        reward_distributor::init_for_testing(ts::ctx(&mut scenario));
    };

    // Update weekly pool amount
    ts::next_tx(&mut scenario, ADMIN);
    {
        let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
        let mut pool = ts::take_shared<RewardPool>(&scenario);

        reward_distributor::set_weekly_pool(&admin_cap, &mut pool, 20_000_000_000); // 20k MUT

        assert!(reward_distributor::weekly_pool_amount(&pool) == 20_000_000_000, 0);

        ts::return_to_sender(&scenario, admin_cap);
        ts::return_shared(pool);
    };

    ts::end(scenario);
}

#[test]
fun test_pause_unpause() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize
    {
        reward_distributor::init_for_testing(ts::ctx(&mut scenario));
    };

    // Pause
    ts::next_tx(&mut scenario, ADMIN);
    {
        let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
        let mut pool = ts::take_shared<RewardPool>(&scenario);

        reward_distributor::pause(&admin_cap, &mut pool);
        assert!(reward_distributor::is_paused(&pool), 0);

        ts::return_to_sender(&scenario, admin_cap);
        ts::return_shared(pool);
    };

    // Unpause
    ts::next_tx(&mut scenario, ADMIN);
    {
        let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
        let mut pool = ts::take_shared<RewardPool>(&scenario);

        reward_distributor::unpause(&admin_cap, &mut pool);
        assert!(!reward_distributor::is_paused(&pool), 1);

        ts::return_to_sender(&scenario, admin_cap);
        ts::return_shared(pool);
    };

    ts::end(scenario);
}

#[test]
#[expected_failure(abort_code = reward_distributor::EArrayLengthMismatch)]
fun test_distribute_mismatched_arrays() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize
    {
        mut_token::init_for_testing(ts::ctx(&mut scenario));
        reward_distributor::init_for_testing(ts::ctx(&mut scenario));
    };

    // Try to distribute with mismatched arrays (should fail)
    ts::next_tx(&mut scenario, ADMIN);
    {
        let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
        let mut pool = ts::take_shared<RewardPool>(&scenario);

        let players = vector[PLAYER1, PLAYER2];
        let points = vector[100, 200, 300]; // Mismatched length

        reward_distributor::distribute_rewards(
            &admin_cap,
            &mut pool,
            players,
            points,
            ts::ctx(&mut scenario)
        );

        ts::return_to_sender(&scenario, admin_cap);
        ts::return_shared(pool);
    };

    ts::end(scenario);
}

#[test]
#[expected_failure(abort_code = reward_distributor::EInsufficientBalance)]
fun test_distribute_insufficient_balance() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize (without depositing tokens)
    {
        mut_token::init_for_testing(ts::ctx(&mut scenario));
        reward_distributor::init_for_testing(ts::ctx(&mut scenario));
    };

    // Try to distribute without sufficient balance (should fail)
    ts::next_tx(&mut scenario, ADMIN);
    {
        let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
        let mut pool = ts::take_shared<RewardPool>(&scenario);

        let players = vector[PLAYER1];
        let points = vector[100];

        reward_distributor::distribute_rewards(
            &admin_cap,
            &mut pool,
            players,
            points,
            ts::ctx(&mut scenario)
        );

        ts::return_to_sender(&scenario, admin_cap);
        ts::return_shared(pool);
    };

    ts::end(scenario);
}

#[test]
#[expected_failure(abort_code = reward_distributor::EContractPaused)]
fun test_distribute_when_paused() {
    let mut scenario = ts::begin(ADMIN);

    // Initialize and pause
    {
        mut_token::init_for_testing(ts::ctx(&mut scenario));
        reward_distributor::init_for_testing(ts::ctx(&mut scenario));
    };

    ts::next_tx(&mut scenario, ADMIN);
    {
        let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
        let mut pool = ts::take_shared<RewardPool>(&scenario);

        reward_distributor::pause(&admin_cap, &mut pool);

        ts::return_to_sender(&scenario, admin_cap);
        ts::return_shared(pool);
    };

    // Try to distribute while paused (should fail)
    ts::next_tx(&mut scenario, ADMIN);
    {
        let admin_cap = ts::take_from_sender<AdminCap>(&scenario);
        let mut pool = ts::take_shared<RewardPool>(&scenario);

        let players = vector[PLAYER1];
        let points = vector[100];

        reward_distributor::distribute_rewards(
            &admin_cap,
            &mut pool,
            players,
            points,
            ts::ctx(&mut scenario)
        );

        ts::return_to_sender(&scenario, admin_cap);
        ts::return_shared(pool);
    };

    ts::end(scenario);
}
