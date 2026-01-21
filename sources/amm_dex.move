module amm_dex::amm_dex;

use sui::coin::Coin;
use sui::object::Self as Object;

#[allow(lint(coin_field))]
public struct LiquidityPool<phantom TA, phantom TB> has key, store {
    id: sui::object::UID,
    reserve_a: Coin<TA>,
    reserve_b: Coin<TB>,
    validator: address,
}

const FEE_BPS: u64 = 30;
const BPS_DENOM: u64 = 10000;

const E_INVALID_AMOUNT: u64 = 0;
const E_AMOUNT_TOO_SMALL: u64 = 1;
const E_INSUFFICIENT_OUTPUT: u64 = 2;
const E_SLIPPAGE_EXCEEDED: u64 = 3;
const E_UNAUTHORIZED: u64 = 4;

public fun initialize_pool<TA, TB>(
    coin_a: Coin<TA>,
    coin_b: Coin<TB>,
    ctx: &mut TxContext
): LiquidityPool<TA, TB> {
    let reserve_a_value = sui::coin::value(&coin_a);
    let reserve_b_value = sui::coin::value(&coin_b);
    
    assert!(reserve_a_value > 0 && reserve_b_value > 0, E_INVALID_AMOUNT);
    
    LiquidityPool {
        id: Object::new(ctx),
        reserve_a: coin_a,
        reserve_b: coin_b,
        validator: sui::tx_context::sender(ctx),
    }
}

fun is_validator<TA, TB>(pool: &LiquidityPool<TA, TB>, caller: address): bool {
    pool.validator == caller
}

fun require_validator<TA, TB>(pool: &LiquidityPool<TA, TB>, caller: address) {
    assert!(is_validator(pool, caller), E_UNAUTHORIZED);
}

public fun execute_swap<TA, TB>(
    reserve_in: &mut Coin<TA>,
    reserve_out: &mut Coin<TB>,
    amount_in: u64,
    min_amount_out: u64
): u64 {
    assert!(amount_in > 0, E_INVALID_AMOUNT);
    
    let fee = (amount_in * FEE_BPS) / BPS_DENOM;
    let amount_in_after_fee = amount_in - fee;
    assert!(amount_in_after_fee > 0, E_AMOUNT_TOO_SMALL);
    
    let reserve_in_value = sui::coin::value(reserve_in);
    let reserve_out_value = sui::coin::value(reserve_out);
    assert!(reserve_in_value > 0 && reserve_out_value > 0, E_INVALID_AMOUNT);
    
    let new_reserve_in = reserve_in_value + amount_in_after_fee;
    let new_reserve_out = (reserve_in_value * reserve_out_value) / new_reserve_in;
    let amount_out = reserve_out_value - new_reserve_out;
    
    assert!(amount_out > 0, E_INSUFFICIENT_OUTPUT);
    assert!(amount_out >= min_amount_out, E_SLIPPAGE_EXCEEDED);
    
    amount_out
}

#[allow(lint(self_transfer))]
fun process_swap<TIn, TOut>(
    reserve_in: &mut Coin<TIn>,
    reserve_out: &mut Coin<TOut>,
    mut coin_in: Coin<TIn>,
    amount_in: u64,
    min_out: u64,
    ctx: &mut TxContext
) {
    let amount_out = execute_swap(reserve_in, reserve_out, amount_in, min_out);
    
    let fee = (amount_in * FEE_BPS) / BPS_DENOM;
    let amount_in_after_fee = amount_in - fee;
    
    let coin_to_pool = sui::coin::split(&mut coin_in, amount_in_after_fee, ctx);
    sui::coin::join(reserve_in, coin_to_pool);
    sui::coin::join(reserve_in, coin_in);
    
    let coin_out = sui::coin::split(reserve_out, amount_out, ctx);
    sui::transfer::public_transfer(coin_out, sui::tx_context::sender(ctx));
}

public fun swap_a_to_b<TA, TB>(
    pool: &mut LiquidityPool<TA, TB>,
    coin_a: Coin<TA>,
    min_b_out: u64,
    ctx: &mut TxContext
) {
    let amount_a_in = sui::coin::value(&coin_a);
    assert!(amount_a_in > 0, E_INVALID_AMOUNT);
    process_swap(&mut pool.reserve_a, &mut pool.reserve_b, coin_a, amount_a_in, min_b_out, ctx);
}

public fun swap_b_to_a<TA, TB>(
    pool: &mut LiquidityPool<TA, TB>,
    coin_b: Coin<TB>,
    min_a_out: u64,
    ctx: &mut TxContext
) {
    let amount_b_in = sui::coin::value(&coin_b);
    assert!(amount_b_in > 0, E_INVALID_AMOUNT);
    process_swap(&mut pool.reserve_b, &mut pool.reserve_a, coin_b, amount_b_in, min_a_out, ctx);
}

public fun get_reserves<TA, TB>(pool: &LiquidityPool<TA, TB>): (u64, u64) {
    (sui::coin::value(&pool.reserve_a), sui::coin::value(&pool.reserve_b))
}

public fun get_validator<TA, TB>(pool: &LiquidityPool<TA, TB>): address {
    pool.validator
}

public fun transfer_validator<TA, TB>(
    pool: &mut LiquidityPool<TA, TB>,
    new_validator: address,
    ctx: &mut TxContext
) {
    require_validator(pool, sui::tx_context::sender(ctx));
    pool.validator = new_validator;
}

public fun calculate_output<TA, TB>(
    pool: &LiquidityPool<TA, TB>,
    amount_in: u64,
    is_a_to_b: bool
): u64 {
    if (amount_in == 0) {
        return 0
    };
    
    let fee = (amount_in * FEE_BPS) / BPS_DENOM;
    let amount_in_after_fee = amount_in - fee;
    
    if (amount_in_after_fee == 0) {
        return 0
    };
    
    let (reserve_a, reserve_b) = get_reserves(pool);
    
    if (reserve_a == 0 || reserve_b == 0) {
        return 0
    };
    
    let (reserve_in, reserve_out) = if (is_a_to_b) {
        (reserve_a, reserve_b)
    } else {
        (reserve_b, reserve_a)
    };
    
    let new_reserve_in = reserve_in + amount_in_after_fee;
    let new_reserve_out = (reserve_in * reserve_out) / new_reserve_in;
    let amount_out = reserve_out - new_reserve_out;
    
    amount_out
}

public fun calculate_fee(amount_in: u64): u64 {
    (amount_in * FEE_BPS) / BPS_DENOM
}

public fun calculate_price<TA, TB>(pool: &LiquidityPool<TA, TB>): (u64, u64) {
    let (reserve_a, reserve_b) = get_reserves(pool);
    if (reserve_a == 0) {
        (0, 1)
    } else {
        (reserve_b, reserve_a)
    }
}
