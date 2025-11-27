/// CharacterNFT - Ocean Creature NFT module
/// Mints character NFTs when creatures reach max level
module smart_contract::character_nft;

use std::string::{Self, String};
use one::object::{Self, UID};
use one::tx_context::{Self, TxContext};
use one::transfer;
use one::display;
use one::package;

// ===== Error Codes =====
const ENotAuthorized: u64 = 1;
const EInvalidMetadata: u64 = 2;

// ===== Structs =====

/// One-time witness for Display creation
public struct CHARACTER_NFT has drop {}

/// Admin capability for minting
public struct MintCap has key, store {
    id: UID,
}

/// NFT Counter to track token IDs
public struct NFTCounter has key {
    id: UID,
    next_token_id: u64,
}

/// Ocean Creature Character NFT
public struct OceanCreatureNFT has key, store {
    id: UID,
    /// Unique token ID
    token_id: u64,
    /// Metadata URI pointing to off-chain data (image, attributes, etc.)
    metadata_uri: String,
    /// Name of the creature (for Display)
    name: String,
    /// Description (for Display)
    description: String,
}

// ===== Events =====

public struct MintEvent has copy, drop {
    token_id: u64,
    recipient: address,
    metadata_uri: String,
}

public struct TransferEvent has copy, drop {
    token_id: u64,
    from: address,
    to: address,
}

public struct BurnEvent has copy, drop {
    token_id: u64,
    owner: address,
}

// ===== Initializer =====

fun init(otw: CHARACTER_NFT, ctx: &mut TxContext) {
    // Create MintCap for backend
    let mint_cap = MintCap {
        id: object::new(ctx),
    };

    // Initialize NFT counter
    let counter = NFTCounter {
        id: object::new(ctx),
        next_token_id: 1, // Start from 1
    };

    // Create Display object for marketplace compatibility
    let publisher = package::claim(otw, ctx);
    let mut display = display::new<OceanCreatureNFT>(&publisher, ctx);

    // Set display fields
    display::add(&mut display, string::utf8(b"name"), string::utf8(b"{name}"));
    display::add(&mut display, string::utf8(b"description"), string::utf8(b"{description}"));
    display::add(&mut display, string::utf8(b"image_url"), string::utf8(b"{metadata_uri}"));
    display::add(&mut display, string::utf8(b"project_name"), string::utf8(b"Ocean GameFi"));
    display::add(&mut display, string::utf8(b"project_url"), string::utf8(b"https://oceangamefi.io"));
    display::add(&mut display, string::utf8(b"creator"), string::utf8(b"Ocean GameFi Team"));

    // Update and freeze display
    display::update_version(&mut display);
    transfer::public_transfer(publisher, tx_context::sender(ctx));
    transfer::public_transfer(display, tx_context::sender(ctx));

    // Transfer capabilities to deployer
    transfer::public_transfer(mint_cap, tx_context::sender(ctx));
    transfer::share_object(counter);
}

// ===== Public Entry Functions =====

/// Mint a new Ocean Creature NFT for a player who reached max level
/// Only callable by backend with MintCap
public entry fun mint_for_max_level(
    mint_cap: &MintCap,
    counter: &mut NFTCounter,
    recipient: address,
    metadata_uri_bytes: vector<u8>,
    name_bytes: vector<u8>,
    description_bytes: vector<u8>,
    ctx: &mut TxContext
) {
    // Validate capability (just having it proves authorization)
    let _ = mint_cap;

    // Validate inputs
    assert!(!std::vector::is_empty(&metadata_uri_bytes), EInvalidMetadata);

    // Get next token ID
    let token_id = counter.next_token_id;
    counter.next_token_id = token_id + 1;

    // Convert bytes to strings
    let metadata_uri = string::utf8(metadata_uri_bytes);
    let name = string::utf8(name_bytes);
    let description = string::utf8(description_bytes);

    // Create NFT
    let nft = OceanCreatureNFT {
        id: object::new(ctx),
        token_id,
        metadata_uri,
        name,
        description,
    };

    // Emit mint event
    one::event::emit(MintEvent {
        token_id,
        recipient,
        metadata_uri: nft.metadata_uri,
    });

    // Transfer to recipient
    transfer::public_transfer(nft, recipient);
}

/// Transfer NFT to another address
public entry fun transfer_nft(
    nft: OceanCreatureNFT,
    recipient: address,
    ctx: &mut TxContext
) {
    let token_id = nft.token_id;

    one::event::emit(TransferEvent {
        token_id,
        from: tx_context::sender(ctx),
        to: recipient,
    });

    transfer::public_transfer(nft, recipient);
}

/// Burn an NFT (optional - for removing unwanted NFTs)
public entry fun burn(
    nft: OceanCreatureNFT,
    ctx: &mut TxContext
) {
    let OceanCreatureNFT { id, token_id, metadata_uri: _, name: _, description: _ } = nft;

    one::event::emit(BurnEvent {
        token_id,
        owner: tx_context::sender(ctx),
    });

    object::delete(id);
}

// ===== Public View Functions =====

/// Get token ID
public fun token_id(nft: &OceanCreatureNFT): u64 {
    nft.token_id
}

/// Get metadata URI
public fun metadata_uri(nft: &OceanCreatureNFT): String {
    nft.metadata_uri
}

/// Get name
public fun name(nft: &OceanCreatureNFT): String {
    nft.name
}

/// Get description
public fun description(nft: &OceanCreatureNFT): String {
    nft.description
}

/// Get next token ID that will be minted
public fun next_token_id(counter: &NFTCounter): u64 {
    counter.next_token_id
}

#[test_only]
/// Test-only initializer
public fun init_for_testing(ctx: &mut TxContext) {
    init(CHARACTER_NFT {}, ctx);
}
