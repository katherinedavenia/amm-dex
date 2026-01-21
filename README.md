# AMM DEX Documentation

## Overview

An Automated Market Maker (AMM) decentralized exchange built on Sui blockchain using Move. Implements a constant product formula (`x * y = k`) for token swaps with a 0.3% swap fee.

## Core Components

### LiquidityPool
Stores two token reserves and a validator address for pool management.

### Key Functions

- **`initialize_pool`**: Creates a new liquidity pool with initial reserves
- **`swap_a_to_b`**: Swaps Token A for Token B (wrapper around unified swap logic)
- **`swap_b_to_a`**: Swaps Token B for Token A (wrapper around unified swap logic)
- **`process_swap`**: Unified internal function handling coin transfers and fee processing
- **`execute_swap`**: Core swap engine implementing constant product formula
- **`get_reserves`**: Returns current pool reserves
- **`get_validator`**: Returns validator address
- **`transfer_validator`**: Transfers validator role to new address
- **`calculate_output`**: Estimates swap output (view function)
- **`calculate_fee`**: Calculates fee amount (view function)
- **`calculate_price`**: Returns current price ratio (view function)

## Swap Mechanism

1. User provides input coin and minimum output amount
2. Fee (0.3%) is deducted from input
3. Constant product formula calculates output: `new_reserve_out = (reserve_in * reserve_out) / (reserve_in + amount_in_after_fee)`
4. Slippage protection ensures output >= minimum requested
5. Fees accumulate in the pool (increasing liquidity)

## Failure Cases

- **E_INVALID_AMOUNT (0)**: 
  - Zero reserves during pool initialization
  - Zero input amount for swap
  - Empty reserves during swap execution

- **E_AMOUNT_TOO_SMALL (1)**: 
  - Input amount after fee deduction equals zero

- **E_INSUFFICIENT_OUTPUT (2)**: 
  - Calculated output amount is zero (rounding loss)

- **E_SLIPPAGE_EXCEEDED (3)**: 
  - Actual output is less than minimum requested output

- **E_UNAUTHORIZED (4)**: 
  - Non-validator attempts to transfer validator role

## Test Cases

### Positive Tests

- **`test_initialize_pool_success`**: Verifies pool creation with valid reserves
- **`test_swap_a_to_b_success`**: Tests successful A→B swap and reserve updates
- **`test_swap_b_to_a_success`**: Tests successful B→A swap and reserve updates
- **`test_multiple_swaps_sequence`**: Verifies multiple sequential swaps work correctly
- **`test_slippage_protection_success`**: Tests swap with reasonable slippage tolerance
- **`test_get_reserves`**: Verifies reserve reading functionality
- **`test_fee_calculation`**: Confirms fees accumulate in pool (k increases)

### Negative Tests

- **`test_initialize_pool_zero_reserve_a`**: Pool initialization fails with zero reserve A
- **`test_initialize_pool_zero_reserve_b`**: Pool initialization fails with zero reserve B
- **`test_swap_a_to_b_zero_amount`**: Swap fails with zero input amount
- **`test_swap_b_to_a_zero_amount`**: Swap fails with zero input amount
- **`test_slippage_exceeded`**: Swap fails when slippage exceeds tolerance
- **`test_slippage_exceeded_b_to_a`**: Swap fails when slippage exceeds tolerance (reverse direction)
- **`test_validator_transfer_unauthorized`**: Non-validator cannot transfer validator role

### Edge Case Tests

- **`test_insufficient_output_due_to_rounding`**: Tests swaps with very small reserves
- **`test_amount_too_small_after_fee`**: Tests with minimal swap amounts
- **`test_calculate_output_view_function`**: Verifies output calculation without executing swap
- **`test_calculate_fee_view_function`**: Tests fee calculation for various amounts
- **`test_calculate_price_view_function`**: Verifies price ratio calculation
- **`test_swap_with_near_empty_reserve`**: Tests swaps when reserves are very small
- **`test_swap_large_amount_relative_to_reserves`**: Tests large swaps with high price impact
- **`test_swap_large_amount_with_strict_slippage`**: Large swap fails with unreasonably strict slippage
- **`test_validator_transfer`**: Verifies validator role transfer functionality

## Fee Structure

- **Fee Rate**: 30 basis points (0.3%)
- **Fee Calculation**: `fee = (amount_in * 30) / 10000`
- **Fee Handling**: Fees accumulate in the pool, increasing liquidity over time

## Security Features

- Input validation for all swap operations
- Slippage protection prevents unfavorable trades
- Reserve validation prevents division by zero
- Validator role for future pool management features
- Atomic operations ensure all-or-nothing execution
