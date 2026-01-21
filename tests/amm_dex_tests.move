#[test_only]
module amm_dex::amm_dex_tests;

use amm_dex::amm_dex;
use sui::test_scenario::{Self as ts, next_tx, ctx};
use sui::coin::Self as coin;

#[test_only]
public struct TEST_COIN_A has drop {}
#[test_only]
public struct TEST_COIN_B has drop {}

const ADMIN: address = @0xA1;
const USER1: address = @0xB1;
const USER2: address = @0xC1;

const INITIAL_RESERVE_A: u64 = 1000000;
const INITIAL_RESERVE_B: u64 = 2000000;
const SWAP_AMOUNT_A: u64 = 10000;
const SWAP_AMOUNT_B: u64 = 20000;

#[test]
fun test_initialize_pool_success() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a, coin_b, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, ADMIN);
        let pool = ts::take_from_sender<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario);
        let (reserve_a, reserve_b) = amm_dex::get_reserves(&pool);
        assert!(reserve_a == INITIAL_RESERVE_A, 100);
        assert!(reserve_b == INITIAL_RESERVE_B, 101);
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_swap_a_to_b_success() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_a = coin::mint_for_testing<TEST_COIN_A>(SWAP_AMOUNT_A, ctx(scenario));
        
        let (initial_reserve_a, initial_reserve_b) = amm_dex::get_reserves(&pool);
        let initial_k = initial_reserve_a * initial_reserve_b;
        
        amm_dex::swap_a_to_b(&mut pool, coin_a, 0, ctx(scenario));
        
        let (new_reserve_a, new_reserve_b) = amm_dex::get_reserves(&pool);
        assert!(new_reserve_a > initial_reserve_a, 200);
        assert!(new_reserve_b < initial_reserve_b, 201);
        
        let new_k = new_reserve_a * new_reserve_b;
        assert!(new_k > initial_k, 202);
        
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_swap_b_to_a_success() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_b = coin::mint_for_testing<TEST_COIN_B>(SWAP_AMOUNT_B, ctx(scenario));
        
        let (initial_reserve_a, initial_reserve_b) = amm_dex::get_reserves(&pool);
        
        amm_dex::swap_b_to_a(&mut pool, coin_b, 0, ctx(scenario));
        
        let (new_reserve_a, new_reserve_b) = amm_dex::get_reserves(&pool);
        assert!(new_reserve_a < initial_reserve_a, 300);
        assert!(new_reserve_b > initial_reserve_b, 301);
        
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_multiple_swaps_sequence() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_a = coin::mint_for_testing<TEST_COIN_A>(SWAP_AMOUNT_A, ctx(scenario));
        amm_dex::swap_a_to_b(&mut pool, coin_a, 0, ctx(scenario));
        ts::return_to_address(ADMIN, pool);
    };
    
    {
        next_tx(scenario, USER2);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_b = coin::mint_for_testing<TEST_COIN_B>(SWAP_AMOUNT_B, ctx(scenario));
        amm_dex::swap_b_to_a(&mut pool, coin_b, 0, ctx(scenario));
        ts::return_to_address(ADMIN, pool);
    };
    
    {
        next_tx(scenario, ADMIN);
        let pool = ts::take_from_sender<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario);
        let (reserve_a, reserve_b) = amm_dex::get_reserves(&pool);
        assert!(reserve_a != INITIAL_RESERVE_A || reserve_b != INITIAL_RESERVE_B, 400);
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_slippage_protection_success() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_a = coin::mint_for_testing<TEST_COIN_A>(SWAP_AMOUNT_A, ctx(scenario));
        let min_b_out: u64 = 1000;
        
        amm_dex::swap_a_to_b(&mut pool, coin_a, min_b_out, ctx(scenario));
        
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_get_reserves() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, ADMIN);
        let pool = ts::take_from_sender<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario);
        let (reserve_a, reserve_b) = amm_dex::get_reserves(&pool);
        assert!(reserve_a == INITIAL_RESERVE_A, 500);
        assert!(reserve_b == INITIAL_RESERVE_B, 501);
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_fee_calculation() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_a = coin::mint_for_testing<TEST_COIN_A>(SWAP_AMOUNT_A, ctx(scenario));
        
        let (initial_reserve_a, initial_reserve_b) = amm_dex::get_reserves(&pool);
        let initial_k = initial_reserve_a * initial_reserve_b;
        
        amm_dex::swap_a_to_b(&mut pool, coin_a, 0, ctx(scenario));
        
        let (new_reserve_a, new_reserve_b) = amm_dex::get_reserves(&pool);
        let new_k = new_reserve_a * new_reserve_b;
        assert!(new_k > initial_k, 600);
        
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}


#[test]
#[expected_failure(abort_code = amm_dex::E_INVALID_AMOUNT)]
fun test_initialize_pool_zero_reserve_a() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a = coin::mint_for_testing<TEST_COIN_A>(0, ctx(scenario));
    let coin_b = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a, coin_b, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    ts::end(scenario_val);
}

#[test]
#[expected_failure(abort_code = amm_dex::E_INVALID_AMOUNT)]
fun test_initialize_pool_zero_reserve_b() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b = coin::mint_for_testing<TEST_COIN_B>(0, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a, coin_b, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    ts::end(scenario_val);
}

#[test]
#[expected_failure(abort_code = amm_dex::E_INVALID_AMOUNT)]
fun test_swap_a_to_b_zero_amount() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_a = coin::mint_for_testing<TEST_COIN_A>(0, ctx(scenario));
        
        amm_dex::swap_a_to_b(&mut pool, coin_a, 0, ctx(scenario));
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
#[expected_failure(abort_code = amm_dex::E_INVALID_AMOUNT)]
fun test_swap_b_to_a_zero_amount() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_b = coin::mint_for_testing<TEST_COIN_B>(0, ctx(scenario));
        
        amm_dex::swap_b_to_a(&mut pool, coin_b, 0, ctx(scenario));
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
#[expected_failure(abort_code = amm_dex::E_SLIPPAGE_EXCEEDED)]
fun test_slippage_exceeded() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_a = coin::mint_for_testing<TEST_COIN_A>(SWAP_AMOUNT_A, ctx(scenario));
        let min_b_out: u64 = INITIAL_RESERVE_B;
        
        amm_dex::swap_a_to_b(&mut pool, coin_a, min_b_out, ctx(scenario));
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
#[expected_failure(abort_code = amm_dex::E_SLIPPAGE_EXCEEDED)]
fun test_slippage_exceeded_b_to_a() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_b = coin::mint_for_testing<TEST_COIN_B>(SWAP_AMOUNT_B, ctx(scenario));
        let min_a_out: u64 = INITIAL_RESERVE_A;
        
        amm_dex::swap_b_to_a(&mut pool, coin_b, min_a_out, ctx(scenario));
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_insufficient_output_due_to_rounding() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(3, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(3, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_a = coin::mint_for_testing<TEST_COIN_A>(1, ctx(scenario));
        amm_dex::swap_a_to_b(&mut pool, coin_a, 0, ctx(scenario));
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_amount_too_small_after_fee() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_a = coin::mint_for_testing<TEST_COIN_A>(1, ctx(scenario));
        amm_dex::swap_a_to_b(&mut pool, coin_a, 0, ctx(scenario));
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}


#[test]
fun test_calculate_output_view_function() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, ADMIN);
        let pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        
        let expected_output = amm_dex::calculate_output(&pool, SWAP_AMOUNT_A, true);
        assert!(expected_output > 0, 700);
        
        let expected_output_reverse = amm_dex::calculate_output(&pool, SWAP_AMOUNT_B, false);
        assert!(expected_output_reverse > 0, 701);
        
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_calculate_fee_view_function() {
    let fee1 = amm_dex::calculate_fee(10000);
    assert!(fee1 == 30, 800);
    
    let fee2 = amm_dex::calculate_fee(100000);
    assert!(fee2 == 300, 801);
    
    let fee3 = amm_dex::calculate_fee(1);
    assert!(fee3 == 0, 802);
    
    let fee4 = amm_dex::calculate_fee(1000);
    assert!(fee4 == 3, 803);
}

#[test]
fun test_calculate_price_view_function() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, ADMIN);
        let pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        
        let (numerator, denominator) = amm_dex::calculate_price(&pool);
        assert!(numerator == INITIAL_RESERVE_B, 900);
        assert!(denominator == INITIAL_RESERVE_A, 901);
        
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_swap_with_near_empty_reserve() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(100, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(100, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let coin_a = coin::mint_for_testing<TEST_COIN_A>(10, ctx(scenario));
        
        amm_dex::swap_a_to_b(&mut pool, coin_a, 0, ctx(scenario));
        
        let (reserve_a, reserve_b) = amm_dex::get_reserves(&pool);
        assert!(reserve_a > 100, 1000);
        assert!(reserve_b < 100, 1001);
        
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_swap_large_amount_relative_to_reserves() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let large_amount = INITIAL_RESERVE_A / 2;
        let coin_a = coin::mint_for_testing<TEST_COIN_A>(large_amount, ctx(scenario));
        
        let expected_output = amm_dex::calculate_output(&pool, large_amount, true);
        let min_b_out = (expected_output * 90) / 100;
        
        amm_dex::swap_a_to_b(&mut pool, coin_a, min_b_out, ctx(scenario));
        
        let (reserve_a, reserve_b) = amm_dex::get_reserves(&pool);
        assert!(reserve_a > INITIAL_RESERVE_A, 1100);
        assert!(reserve_b < INITIAL_RESERVE_B, 1101);
        
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
#[expected_failure(abort_code = amm_dex::E_SLIPPAGE_EXCEEDED)]
fun test_swap_large_amount_with_strict_slippage() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        let large_amount = INITIAL_RESERVE_A / 2;
        let coin_a = coin::mint_for_testing<TEST_COIN_A>(large_amount, ctx(scenario));
        let min_b_out = INITIAL_RESERVE_B;
        
        amm_dex::swap_a_to_b(&mut pool, coin_a, min_b_out, ctx(scenario));
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
fun test_validator_transfer() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, ADMIN);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        
        let current_validator = amm_dex::get_validator(&pool);
        assert!(current_validator == ADMIN, 1200);
        
        amm_dex::transfer_validator(&mut pool, USER1, ctx(scenario));
        
        let new_validator = amm_dex::get_validator(&pool);
        assert!(new_validator == USER1, 1201);
        
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}

#[test]
#[expected_failure(abort_code = amm_dex::E_UNAUTHORIZED)]
fun test_validator_transfer_unauthorized() {
    let mut scenario_val = ts::begin(ADMIN);
    let scenario = &mut scenario_val;
    
    let coin_a_init = coin::mint_for_testing<TEST_COIN_A>(INITIAL_RESERVE_A, ctx(scenario));
    let coin_b_init = coin::mint_for_testing<TEST_COIN_B>(INITIAL_RESERVE_B, ctx(scenario));
    
    {
        let pool = amm_dex::initialize_pool(coin_a_init, coin_b_init, ctx(scenario));
        transfer::public_transfer(pool, ADMIN);
    };
    
    {
        next_tx(scenario, USER1);
        let mut pool = ts::take_from_address<amm_dex::LiquidityPool<TEST_COIN_A, TEST_COIN_B>>(scenario, ADMIN);
        amm_dex::transfer_validator(&mut pool, USER2, ctx(scenario));
        ts::return_to_address(ADMIN, pool);
    };
    
    ts::end(scenario_val);
}
