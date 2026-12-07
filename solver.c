/*
 * solver.c - Starter for Cache Lab Bonus.
 * solve() is called once per mystery cache. See solver.h and README.md.
 */
#include "solver.h"

#include "stdlib.h"

/* A much stronger rng, since rand() is easy to hack. */
uint32_t game() {
    uint32_t now = rand();
    uint32_t x = now;
    now = (now % 4) + 1;
    while (now --> 0) {
        x = rand();
    }
    x ^= x >> 16;
    x *= 0x7feb352dU;
    x ^= x >> 15;
    x *= 0x846ca68bU;
    x ^= x >> 16;
    return x;
}

void solve(void)
{
    int b = 0, s = 0, E = 0, policy = 0, wa = 0;

    /* Load block 0. The first power-of-two offset that misses is its size. */
    cache_flush();
    cache_load(0);
    for (; b < 31 && cache_load(1u << b); b++);

    /* Get E */
    cache_flush();
    for (; E <= 16 ; E++) {
        uint32_t addr = 0;
        for (int i = 0; (1 << i) <= E; i++) {
            if ((E >> i) & 1) {
                addr |= (1u << (31 - i));
            }
        }
        cache_load(addr);
        
        for (int e = 0; e < E; e++) {
            addr = 0;
            for (int i = 0; (1 << i) <= e; i++) {
                if ((e >> i) & 1) {
                    addr |= (1u << (31 - i));
                }
            }
            if (!cache_load(addr)) {
                goto Found_E;
            }
        }
    }

    Found_E:

    /* Get s */
    cache_flush();
    for (int i = 0; i < E; i++) {
        uint32_t addr = 0;
        for (int j = 0; (1 << j) <= i; j++) {
            if ((i >> j) & 1) {
                addr |= (1u << (31 - j));
            }
        }
        cache_load(addr);
    }
    for (; ; s++) {
        for (int i = 0; i < E; i++) {
            uint32_t addr = 1u << (b + s);
            for (int j = 0; (1 << j) <= i; j++) {
                if ((i >> j) & 1) {
                    addr |= (1u << (31 - j));
                }
            }
            cache_load(addr);
        }
        for (int e = 0; e < E; e++) {
            uint32_t addr = 0;
            for (int i = 0; (1 << i) <= e; i++) {
                if ((e >> i) & 1) {
                    addr |= (1u << (31 - i));
                }
            }
            if (!cache_load(addr)) {
                goto Found_s;
            }
        }
    }

    Found_s:

    /* Decide policy */
    cache_flush();
    srand(1231);

    uint32_t is_lru = 1, is_fifo = 1;
    uint32_t lru_tick[24];
    uint32_t lru_item[24];
    uint32_t q[24];
    uint32_t head = 0, tail = 0;

    if (E == 1) {
        goto Found_policy;
    }

    // init lru
    for (uint32_t i = 0; i < 24; i++) {
        lru_tick[i] = 0;
        lru_item[i] = (uint32_t)-1;
        q[i] = (uint32_t)-1;
    }
    head = E;

    for (uint32_t tick = 1; tick <= 12345; tick++) {
        uint32_t addr = (game() % (E * 2)) << (s + b);
        
        // simulate LRU
        uint32_t lru_result = 0;
        uint32_t old = 0;
        for (uint32_t i = 0; i < E; i++) {
            if (lru_item[i] == addr) {
                lru_tick[i] = tick;
                lru_result = 1;
                break;
            }
            if (lru_tick[i] < lru_tick[old]) {
                old = i;
            }
        }
        if (!lru_result) {
            lru_item[old] = addr;
            lru_tick[old] = tick;
        }

        // simulate fifo
        uint32_t fifo_result = 0;
        for (uint32_t i = tail; i != head; i = (i + 1) % 24) {
            if (q[i] == addr) {
                fifo_result = 1;
                break;
            }
        }
        if (!fifo_result) {
            q[head] = addr;
            head = (head + 1) % 24;
            tail = (tail + 1) % 24;
        }

        // compare real outcome
        uint32_t res = (uint32_t)cache_load(addr);
        if (res != lru_result) {
            is_lru = 0;
        }
        if (res != fifo_result) {
            is_fifo = 0;
        }
        if (is_lru == 0 && is_fifo == 0) break;
    }

    if (is_lru) policy = POLICY_LRU;
    else if (is_fifo) policy = POLICY_FIFO;
    else policy = POLICY_RANDOM;

    Found_policy:

    /* Decide WA */
    cache_flush();
    cache_store(0);
    if (cache_load(0)) {
        wa = 1;
    } else {
        wa = 0;
    }

    /* Report */
    cache_flush();
    report(b, s, E, policy, wa);
}
