/// RewardDistributor - Weekly season reward distribution system
/// Distributes MUT tokens based on player performance points
module smart_contract::reward_distributor;

use one::object::{Self, UID};
use one::tx_context::{Self, TxContext};
use one::transfer;
use one::coin::{Self, Coin};
use one::balance::{Self, Balance};
use smart_contract::mut_token::MUT_TOKEN;

// ===== Error Codes =====
const ENotAuthorized: u64 = 1;
const EArrayLengthMismatch: u64 = 2;
const EInsufficientBalance: u64 = 3;
const EZeroPoints: u64 = 4;
const EEmptyDistribution: u64 = 5;
const EContractPaused: u64 = 6;
const EInvalidAmount: u64 = 7;

// ===== Structs =====

/// Admin capability for privileged operations
public struct AdminCap has key, store {
    id: UID,
}

/// Main reward pool and distribution state
public struct RewardPool has key {
    id: UID,
    /// Pool balance of MUT tokens
    balance: Balance<MUT_TOKEN>,
    /// Fixed weekly reward amount
    weekly_reward_pool: u64,
    /// Current season number
    season_number: u64,
    /// Total distributions completed
    distribution_count: u64,
    /// Emergency pause flag
    is_paused: bool,
}

/// Record of a single distribution for history tracking
public struct DistributionRecord has copy, drop, store {
    season_number: u64,
    total_players: u64,
    total_points: u64,
    total_rewards: u64,
    timestamp: u64,
}

// ===== Events =====

public struct DistributionEvent has copy, drop {
    season_number: u64,
    player: address,
    points: u64,
    reward_amount: u64,
}

public struct SeasonCompleteEvent has copy, drop {
    season_number: u64,
    total_players: u64,
    total_points: u64,
    total_rewards: u64,
}

public struct PoolUpdatedEvent has copy, drop {
    old_amount: u64,
    new_amount: u64,
}

public struct PauseEvent has copy, drop {
    is_paused: bool,
}

public struct DepositEvent has copy, drop {
    amount: u64,
    new_balance: u64,
}

// ===== Initializer =====

fun init(ctx: &mut TxContext) {
    // Create admin capability
    let admin_cap = AdminCap {
        id: object::new(ctx),
    };

    // Create reward pool with 10,000 MUT default weekly pool
    let reward_pool = RewardPool {
        id: object::new(ctx),
        balance: balance::zero<MUT_TOKEN>(),
        weekly_reward_pool: 10_000_000_000, // 10,000 MUT with 6 decimals
        season_number: 1,
        distribution_count: 0,
        is_paused: false,
    };

    // Transfer capabilities and share pool
    transfer::public_transfer(admin_cap, tx_context::sender(ctx));
    transfer::share_object(reward_pool);
}

// ===== Public Entry Functions =====

/// Deposit MUT tokens into the reward pool
public entry fun deposit(
    pool: &mut RewardPool,
    coin: Coin<MUT_TOKEN>,
) {
    let amount = coin::value(&coin);
    let coin_balance = coin::into_balance(coin);
    balance::join(&mut pool.balance, coin_balance);

    one::event::emit(DepositEvent {
        amount,
        new_balance: balance::value(&pool.balance),
    });
}

/// Distribute rewards to players based on their points
/// Points are proportional to their contribution in the season
public entry fun distribute_rewards(
    _admin_cap: &AdminCap,
    pool: &mut RewardPool,
    players: vector<address>,
    points: vector<u64>,
    ctx: &mut TxContext
) {
    // Check if paused
    assert!(!pool.is_paused, EContractPaused);

    // Validate inputs
    let player_count = std::vector::length(&players);
    assert!(player_count > 0, EEmptyDistribution);
    assert!(player_count == std::vector::length(&points), EArrayLengthMismatch);

    // Calculate total points
    let mut total_points: u64 = 0;
    let mut i = 0;
    while (i < player_count) {
        let player_points = *std::vector::borrow(&points, i);
        total_points = total_points + player_points;
        i = i + 1;
    };

    assert!(total_points > 0, EZeroPoints);

    // Check sufficient balance
    let available_balance = balance::value(&pool.balance);
    assert!(available_balance >= pool.weekly_reward_pool, EInsufficientBalance);

    // Distribute rewards proportionally
    let mut total_distributed = 0;
    i = 0;
    while (i < player_count) {
        let player = *std::vector::borrow(&players, i);
        let player_points = *std::vector::borrow(&points, i);

        // Calculate reward: (player_points * weekly_pool) / total_points
        let reward_amount = (player_points * pool.weekly_reward_pool) / total_points;

        if (reward_amount > 0) {
            // Split from pool balance
            let reward_balance = balance::split(&mut pool.balance, reward_amount);
            let reward_coin = coin::from_balance(reward_balance, ctx);

            // Transfer to player
            transfer::public_transfer(reward_coin, player);

            // Emit event
            one::event::emit(DistributionEvent {
                season_number: pool.season_number,
                player,
                points: player_points,
                reward_amount,
            });

            total_distributed = total_distributed + reward_amount;
        };

        i = i + 1;
    };

    // Update pool state
    pool.distribution_count = pool.distribution_count + 1;

    // Emit season complete event
    one::event::emit(SeasonCompleteEvent {
        season_number: pool.season_number,
        total_players: player_count,
        total_points,
        total_rewards: total_distributed,
    });

    // Increment season for next distribution
    pool.season_number = pool.season_number + 1;
}

/// Update the weekly reward pool amount (admin only)
public entry fun set_weekly_pool(
    _admin_cap: &AdminCap,
    pool: &mut RewardPool,
    new_amount: u64,
) {
    assert!(new_amount > 0, EInvalidAmount);

    let old_amount = pool.weekly_reward_pool;
    pool.weekly_reward_pool = new_amount;

    one::event::emit(PoolUpdatedEvent {
        old_amount,
        new_amount,
    });
}

/// Pause distributions (emergency control)
public entry fun pause(
    _admin_cap: &AdminCap,
    pool: &mut RewardPool,
) {
    pool.is_paused = true;

    one::event::emit(PauseEvent {
        is_paused: true,
    });
}

/// Unpause distributions
public entry fun unpause(
    _admin_cap: &AdminCap,
    pool: &mut RewardPool,
) {
    pool.is_paused = false;

    one::event::emit(PauseEvent {
        is_paused: false,
    });
}

/// Emergency withdrawal (admin only, for migration or critical issues)
public entry fun emergency_withdraw(
    _admin_cap: &AdminCap,
    pool: &mut RewardPool,
    amount: u64,
    recipient: address,
    ctx: &mut TxContext
) {
    let available_balance = balance::value(&pool.balance);
    assert!(amount <= available_balance, EInsufficientBalance);

    let withdraw_balance = balance::split(&mut pool.balance, amount);
    let withdraw_coin = coin::from_balance(withdraw_balance, ctx);

    transfer::public_transfer(withdraw_coin, recipient);
}

// ===== Public View Functions =====

/// Get current season number
public fun current_season(pool: &RewardPool): u64 {
    pool.season_number
}

/// Get weekly reward pool amount
public fun weekly_pool_amount(pool: &RewardPool): u64 {
    pool.weekly_reward_pool
}

/// Get total distribution count
public fun distribution_count(pool: &RewardPool): u64 {
    pool.distribution_count
}

/// Get pool balance
public fun pool_balance(pool: &RewardPool): u64 {
    balance::value(&pool.balance)
}

/// Check if paused
public fun is_paused(pool: &RewardPool): bool {
    pool.is_paused
}

#[test_only]
/// Test-only initializer
public fun init_for_testing(ctx: &mut TxContext) {
    init(ctx);
}
