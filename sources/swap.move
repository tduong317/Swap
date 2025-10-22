module swap::swap {
    use std::option::{Self, Option};
    use sui::table::{Self, Table};
    use sui::tx_context::{Self, TxContext};
    use sui::object::{Self, UID};
    use sui::coin::{Self, Coin};
    use sui::balance::{Self, Balance};

    /// Pool giữa 2 token A và B
    public struct Pool<A, B> has key {
        id: UID,
        balance_a: Balance<A>,
        balance_b: Balance<B>,
        liquidity: Table<address, u64>, // mỗi LP -> số share
        total_share: u64,
        is_initialized: bool,
    }

    /// Tạo pool mới giữa token A và B
    public fun create_pool<A, B>(ctx: &mut TxContext): Pool<A, B> {
        Pool {
            id: object::new(ctx),
            balance_a: balance::zero<A>(),
            balance_b: balance::zero<B>(),
            liquidity: table::new<address, u64>(ctx),
            total_share: 0,
            is_initialized: false,
        }   
    }

    /// Thêm thanh khoản vào pool
    public fun add_liquidity<A, B>(
    pool: &mut Pool<A, B>,
    coin_a: Coin<A>,
    coin_b: Coin<B>,
    ctx: &mut TxContext,
) {
    let new_amount_a = coin::value(&coin_a);
    let new_amount_b = coin::value(&coin_b);

    let old_amount_a = balance::value(&pool.balance_a);
    let old_amount_b = balance::value(&pool.balance_b);

    // If pool not initialized, mark as initialized
    if (!pool.is_initialized) {
        pool.is_initialized = true;
    } else {
        // Enforce price ratio consistency
        assert!(new_amount_a * old_amount_b == new_amount_b * old_amount_a, 0);
    };

    // Convert coins into balances (move, not borrow)
    let new_balance_a = coin::into_balance(coin_a);
    let new_balance_b = coin::into_balance(coin_b);

    // Merge balances into pool
    balance::join(&mut pool.balance_a, new_balance_a);
    balance::join(&mut pool.balance_b, new_balance_b);

    // Update LP shares
    let lp_addr = tx_context::sender(ctx);

    let prev_share = if (table::contains(&pool.liquidity, lp_addr)) {
        *table::borrow(&pool.liquidity, lp_addr)
    } else {
        0
    };

    let added_share = new_amount_a + new_amount_b;
    let new_share = prev_share + added_share;

    if (table::contains(&pool.liquidity, lp_addr)) {
        table::remove(&mut pool.liquidity, lp_addr);
    };
    table::add(&mut pool.liquidity, lp_addr, new_share);

        pool.total_share = pool.total_share + added_share;
    }

    /// Rút thanh khoản khỏi pool
    public fun remove_liquidity<A, B>(
    pool: &mut Pool<A, B>,
    share: u64,
    ctx: &mut TxContext,
): (Coin<A>, Coin<B>) {
    // ✅ Lấy địa chỉ người gửi từ TxContext
    let lp_addr = tx_context::sender(ctx);

    (coin::zero<A>(ctx), coin::zero<B>(ctx))
}

    /// Swap A -> B theo công thức x*y=k
    public fun remove_liquidity_v2<A, B>(
    pool: &mut Pool<A, B>,
    share: u64,
    ctx: &mut TxContext,
): (Coin<A>, Coin<B>) {
    let lp_addr = tx_context::sender(ctx);

    assert!(table::contains(&pool.liquidity, lp_addr), 1);
    let prev_share = table::remove(&mut pool.liquidity, lp_addr);
    assert!(share <= prev_share, 2);

    let total_share = pool.total_share;
    let share_ratio = share as u128;

    let total_a = balance::value(&pool.balance_a);
    let total_b = balance::value(&pool.balance_b);

    let amount_a = ((total_a as u128) * share_ratio / (total_share as u128)) as u64;
    let amount_b = ((total_b as u128) * share_ratio / (total_share as u128)) as u64;

    let withdraw_a = balance::split(&mut pool.balance_a, amount_a);
    let withdraw_b = balance::split(&mut pool.balance_b, amount_b);

    let coin_a = coin::from_balance(withdraw_a, ctx);
    let coin_b = coin::from_balance(withdraw_b, ctx);

    let new_share = prev_share - share;
    if (new_share > 0) {
        table::add(&mut pool.liquidity, lp_addr, new_share);
    };

    pool.total_share = total_share - share;
    (coin_a, coin_b)
}

    /// Swap B -> A theo công thức x*y=k
    public fun swap_b_to_a<A, B>(
    pool: &mut Pool<A, B>,
    coin_b_in: Coin<B>, // không cần mut nữa
    ctx: &mut TxContext,
): Coin<A> {
    let amount_in = coin::value(&coin_b_in);

    let old_balance_a = balance::value(&pool.balance_a);
    let old_balance_b = balance::value(&pool.balance_b);

    // ✅ move coin_b_in để chuyển thành Balance<B>
    let balance_b_in = coin::into_balance(coin_b_in);

    // ✅ cộng vào pool
    balance::join(&mut pool.balance_b, balance_b_in);

    // ✅ tính theo công thức x * y = k
    let new_balance_b = balance::value(&pool.balance_b);
    let k = (old_balance_a as u128) * (old_balance_b as u128);
    let new_balance_a = (k / (new_balance_b as u128)) as u64;
    let amount_out = old_balance_a - new_balance_a;

    // ✅ tách lượng token A tương ứng
    let withdraw_a = balance::split(&mut pool.balance_a, amount_out);

    // ✅ chuyển balance A thành coin A trả về cho người dùng
    let coin_a_out = coin::from_balance(withdraw_a, ctx);

    coin_a_out
}
}
