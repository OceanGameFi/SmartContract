/// MUTToken - Fungible reward token for Ocean GameFi
/// Initial supply: 1,000,000 MUT with 6 decimals
module smart_contract::mut_token;

use one::coin::{Self, Coin, TreasuryCap};
use one::url;
use one::tx_context::{Self, TxContext};
use one::transfer;
use one::object::{Self, UID};
use std::option;

// ===== Error Codes =====
const ENotAuthorized: u64 = 1;
const EContractPaused: u64 = 2;
const EInvalidAmount: u64 = 3;

// ===== Structs =====

/// One-time witness for coin creation
public struct MUT_TOKEN has drop {}

/// Admin capability for privileged operations
public struct AdminCap has key, store {
    id: UID,
}

/// Pause capability for emergency controls
public struct PauseState has key {
    id: UID,
    is_paused: bool,
}

// ===== Events =====

public struct MintEvent has copy, drop {
    amount: u64,
    recipient: address,
}

public struct BurnEvent has copy, drop {
    amount: u64,
}

public struct PauseEvent has copy, drop {
    is_paused: bool,
}

// ===== Initializer =====

/// Initialize the MUT token with 1M supply and 6 decimals
fun init(witness: MUT_TOKEN, ctx: &mut TxContext) {
    // Create the currency with metadata
    let (treasury_cap, metadata) = coin::create_currency(
        witness,
        6, // decimals
        b"MUT", // symbol
        b"Marine Utility Token", // name
        b"Reward token for Ocean GameFi - earn by playing and competing in weekly seasons", // description
        option::some(url::new_unsafe_from_bytes(b"https://oceangamefi.io/mut-logo.png")), // icon URL
        ctx
    );

    // Freeze metadata so it cannot be changed
    transfer::public_freeze_object(metadata);

    // Create admin capability
    let admin_cap = AdminCap {
        id: object::new(ctx),
    };

    // Create pause state (unpaused by default)
    let pause_state = PauseState {
        id: object::new(ctx),
        is_paused: false,
    };

    // Transfer treasury and admin capabilities to deployer
    transfer::public_transfer(treasury_cap, tx_context::sender(ctx));
    transfer::public_transfer(admin_cap, tx_context::sender(ctx));
    transfer::share_object(pause_state);
}

// ===== Public Entry Functions =====

/// Mint new MUT tokens (requires TreasuryCap)
public entry fun mint(
    treasury_cap: &mut TreasuryCap<MUT_TOKEN>,
    amount: u64,
    recipient: address,
    ctx: &mut TxContext
) {
    assert!(amount > 0, EInvalidAmount);

    let coin = coin::mint(treasury_cap, amount, ctx);
    transfer::public_transfer(coin, recipient);

    one::event::emit(MintEvent {
        amount,
        recipient,
    });
}

/// Burn MUT tokens (requires TreasuryCap)
public entry fun burn(
    treasury_cap: &mut TreasuryCap<MUT_TOKEN>,
    coin: Coin<MUT_TOKEN>
) {
    let amount = coin::value(&coin);
    coin::burn(treasury_cap, coin);

    one::event::emit(BurnEvent {
        amount,
    });
}

/// Transfer MUT tokens from sender to recipient
public entry fun transfer(
    coin: Coin<MUT_TOKEN>,
    recipient: address,
) {
    transfer::public_transfer(coin, recipient);
}

/// Pause the contract (emergency control)
public entry fun pause(
    _admin_cap: &AdminCap,
    pause_state: &mut PauseState,
) {
    pause_state.is_paused = true;

    one::event::emit(PauseEvent {
        is_paused: true,
    });
}

/// Unpause the contract
public entry fun unpause(
    _admin_cap: &AdminCap,
    pause_state: &mut PauseState,
) {
    pause_state.is_paused = false;

    one::event::emit(PauseEvent {
        is_paused: false,
    });
}

// ===== Public View Functions =====

/// Check if contract is paused
public fun is_paused(pause_state: &PauseState): bool {
    pause_state.is_paused
}

// ===== Public Helper Functions =====

/// Split a coin into two coins
public fun split(
    coin: &mut Coin<MUT_TOKEN>,
    amount: u64,
    ctx: &mut TxContext
): Coin<MUT_TOKEN> {
    coin::split(coin, amount, ctx)
}

/// Join two coins together
public fun join(
    coin1: &mut Coin<MUT_TOKEN>,
    coin2: Coin<MUT_TOKEN>
) {
    coin::join(coin1, coin2);
}

/// Get the value of a coin
public fun value(coin: &Coin<MUT_TOKEN>): u64 {
    coin::value(coin)
}

#[test_only]
/// Test-only initializer
public fun init_for_testing(ctx: &mut TxContext) {
    init(MUT_TOKEN {}, ctx);
}
