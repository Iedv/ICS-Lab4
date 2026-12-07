#set page(
  paper: "a4",
  margin: (x: 2.2cm, y: 2.0cm),
  numbering: "1",
  number-align: center,
)
#set text(font: "SimSun", size: 11pt, lang: "zh")
#set par(justify: true, leading: 0.85em, spacing: 1.0em, first-line-indent: 2em)
// 代码块用等宽字体；中文注释单独指定为微软雅黑
#show raw: set text(font: ("Consolas", "DejaVu Sans Mono", "Microsoft YaHei"), size: 9pt)
#show raw.where(block: true): it => block(
  fill: luma(246),
  inset: 8pt,
  radius: 3pt,
  width: 100%,
  it,
)
#show heading: set text(weight: "bold")
#show heading: set block(above: 1.1em, below: 0.6em)

#align(center)[
  #v(0.6em)
  #text(size: 20pt, weight: "bold")[Cache Lab 实验报告]
  #v(0.3em)
  #text(size: 11pt)[复旦大学 · 计算机系统基础（2026 年秋季学期）· Lab4]
  #v(0.15em)
]
#line(length: 100%, stroke: 0.6pt)

= 一、实验概述

本实验配套 CS:APP 第 6 章的高速缓存，共四个部分：*Part A* 补全 `csim.c` 的单次访存模拟；*Part B* 在 `s = 5, E = 1, b = 5`（32 组、直接映射、32 字节块、共 1KB）的缓存模型下优化矩阵转置；*Part C* 在同一模型下优化矩阵乘法；*Bonus* 只靠读写探测反推一个未知缓存的全部参数。四部分均通过编译（`-Wall -Werror` 无警告），自动评测结果如下：

#v(0.3em)
#align(center)[
  #table(
    columns: (auto, auto, auto, auto),
    inset: 6pt,
    align: (left, center, center, left),
    stroke: 0.4pt,
    table.header([*部分*], [*满分*], [*实测*], [*关键指标*]),
    [Part A　缓存模拟], [35], [35.000], [`test-csim` 原始分 27/27],
    [Part B　32×32 转置], [12], [12.000], [286 misses（满分线 ≤300）],
    [Part B　64×64 转置], [12], [12.000], [1142 misses（满分线 ≤1300）],
    [Part B　61×67 转置], [16], [16.000], [1884 misses（满分线 ≤2000）],
    [Part C　32×32 乘法], [25], [25.000], [3722 misses（满分线 ≤3999）],
    [Bonus　缓存逆向], [10], [10.000], [几何 8/8，写分配 8/8，策略 6/6],
    [*合计*], [*110*], [*110.000*], [],
  )
]
#v(0.3em)

= 二、Part A：缓存模拟器

== 2.1 地址划分与 LRU

缓存有 $S = 2^s$ 组、每组 $E$ 行、块大小 $B = 2^b$ 字节，替换策略 LRU；题目保证每次访存不跨块，因此只需按地址求组索引与标记。把 64 位地址拆成*块偏移（低 $b$ 位）*、*组索引（接着 $s$ 位）*、*标记（其余高位）*三段。为避免 $s + b = 64$ 时移位数等于 64 的未定义行为，把 $b$ 拆成 $b_1 = b / 2$、$b_2 = b - b_1$ 两次移位：

```c
int b1 = b / 2, b2 = b - b1;
uint64_t index = ((addr >> b1) >> b2) & ((1ULL << s) - 1);  /* 组索引 */
uint64_t tag   = (((addr >> s) >> b1) >> b2);               /* 标记 */
```

`index` 即 `addr >> b` 的低 $s$ 位，`tag` 即 `addr >> (s+b)`；当 $s = 0$ 时掩码为 0，组索引恒为 0，也自然成立。

每行记录 `valid`、`tag` 和 `last_used`，用一个只增不减的计数器 `tick` 表示“最近使用时间”：命中或调入时刷新为当前 `tick`，替换时选组内 `last_used` 最小的行。`access_cache()` 的流程为：

```c
static void access_cache(uint64_t addr)
{
    tick++;
    int b1 = b / 2, b2 = b - b1;
    uint64_t index = ((addr >> b1) >> b2) & ((1ULL << s) - 1);
    uint64_t tag   = (((addr >> s) >> b1) >> b2);

    int free_idx = -1, arg_LRU = 0;
    for (size_t i = 0; i < E; i++) {
        if (cache[index * E + i].valid == 0) {
            free_idx = i;                              /* 记录空闲行 */
        } else {
            if (cache[index * E + i].tag == tag) {     /* 命中 */
                hits++;
                if (verbose) printf(" hit");
                cache[index * E + i].last_used = tick;
                return;
            }
            if (cache[index * E + i].last_used <        /* 维护最久未用行 */
                cache[index * E + arg_LRU].last_used)
                arg_LRU = i;
        }
    }

    misses++;
    if (free_idx != -1) {                               /* 占用空闲行 */
        if (verbose) printf(" miss");
        cache[index * E + free_idx].valid    = 1;
        cache[index * E + free_idx].tag      = tag;
        cache[index * E + free_idx].last_used = tick;
    } else {                                            /* 替换最久未用行 */
        evictions++;
        if (verbose) printf(" miss eviction");
        cache[index * E + arg_LRU].tag       = tag;
        cache[index * E + arg_LRU].last_used = tick;
    }
}
```

要点：一次访问只计一次 `miss`；命中空闲行则直接占用，否则替换 LRU 行并把 `evictions` 加一——*一次替换同时计为一次缺失*。数组按“组内 $E$ 行连续”存放，`cache[index * E + i]` 即第 `index` 组第 `i` 行。`-v` 时按题目要求追加 `" hit"`、`" miss"`、`" miss eviction"`（前导空格、不换行），操作符与换行由框架输出；框架跳过 `I`，遇到 `M` 对同一地址调用两次，因此一次 `M` 可能表现为“miss + hit”。

== 2.2 运行效果

`./test-csim` 的 8 个测例与参考模拟器逐项一致，原始分 27/27：

```text
                        Your simulator     Reference simulator
Points (s,E,b)    Hits  Misses  Evicts    Hits  Misses  Evicts
     3 (1,1,1)       9       8       6       9       8       6  traces/yi2.trace
     3 (4,2,4)       4       5       2       4       5       2  traces/yi.trace
     3 (2,1,4)       2       3       1       2       3       1  traces/dave.trace
     3 (2,1,3)     167      71      67     167      71      67  traces/trans.trace
     3 (2,2,3)     201      37      29     201      37      29  traces/trans.trace
     3 (2,4,3)     212      26      10     212      26      10  traces/trans.trace
     3 (5,1,5)     231       7       0     231       7       0  traces/trans.trace
     6 (5,1,5)  265189   21775   21743  265189   21775   21743  traces/long.trace
    27
Non-scoring checks (-v output)
  (4,1,4) traces/yi.trace  PASS      (0,2,0) traces/csim-boundary.trace  PASS
  (0,1,64) traces/csim-boundary.trace  PASS   (1,1,63) traces/csim-boundary.trace  PASS
```

非计分检查覆盖 $s = 0$ 与 $s + b = 64$ 的边界，说明地址划分在边界同样正确。`-v` 逐条输出也与参考一致：

```text
L 10,1 miss
M 20,1 miss hit
L 22,1 hit
S 18,1 hit
L 110,1 miss eviction
L 210,1 miss eviction
M 12,1 miss eviction hit
hits:4 misses:5 evictions:3
```

= 三、Part B：矩阵转置

== 3.1 缓存模型与地址映射

`int` 占 4 字节，一个块恰好 8 个连续 `int`。对行主序的 $N times M$ 矩阵，元素 $(i, j)$ 的字节偏移为 $4 (i M + j)$，其组索引为

$ "set"(i, j) = floor((4 (i M + j)) / 32) "mod" 32 = floor((i M + j) / 8) "mod" 32. $

即*同一行每 8 个连续元素落入同一组*。转置读 `A[i][j]`、写 `B[j][i]`；分块让数据在被替换前多次复用，是本部分的核心技巧，而 A、B 行跨度不同带来的冲突需要单独处理。

== 3.2 32×32：8×8 分块 + 对角块错位

32×32 每个矩阵 4KB = 4 倍缓存。取 8×8 分块，块内 A 有 8 行、B 有 8 列，正好占用同样的 8 个组。固定行 $i$ 时，A 的一行 8 个元素同属一个块，组索引为 $(4 i + j_"b")$ 对 32 取模（$j_"b"$ 为分块列号）；写 `B[j][i]` 时 $j$ 取遍 8 个值落在组 $(4 j + i_"b")$ 对 32 取模。

- *非对角块*（`ii != jj`）：读 A 一行、写 B 的 8 处，读写组错开，冲突不严重。
- *对角块*（`ii == jj`）：当 $j = i$ 时，写 `B[i][i]` 的组与刚读入的 A 那一行相同，直接映射下会把 A 的行立即挤出，导致其后 $j > i$ 的 `A[i][j]` 全部重新缺失。

本实现用“*错位暂存 + 末尾 XOR 交换*”避开这一冲突：对角块的转置结果先写到错开一个分块的位置 `B[(j+8) mod 32][(i+8) mod 32]`（其组与 A 的读所在组相差 $(4(i-j)+1)$，模 32 永不为 0），全部处理完后再交换回 `B[j][i]`：

```c
/* 第一遍：对角块写到错位位置 */
B[(j + block) % M][(i + block) % N] = A[i][j];

/* 第二遍：把错位值交换回 B[j][i]（XOR 交换） */
B[j][i]                 ^= B[(j+block)%M][(i+block)%N];
B[(j+block)%M][(i+block)%N] ^= B[j][i];
B[j][i]                 ^= B[(j+block)%M][(i+block)%N];
```

（源码中该交换写成一行链式 `^=`，此处展开为等价的顺序 XOR。）

== 3.3 64×64：8×8 分块 + 4×4 寄存器中转

64×64 每个矩阵 16KB，每行 8 个块；行号除以 4 的商决定这一行占用的 8 个组，即*连续 4 行就占满全部 32 组*，故 8×8 分块“读一行写 8 处”仍会严重冲突。解决办法是把 8×8 块再细分为四个 4×4 子块，并用 `tmp[4]` 中转：先把 A 的左上、右上转置写入 B 的左上、右上（右上是临时的），再把 A 的左下转置进 B 的右上、把暂存值经 `tmp[4]` 移入 B 的左下，最后写右下：

```c
for (i = ii; i < ii + block/2; i++)
    for (j = jj; j < jj + block/2; j++) {
        B[i][j]           = A[j][i];             /* 左上 */
        B[i][j + block/2] = A[j][i + block/2];   /* 暂存右上 */
    }
for (i = ii; i < ii + block/2; i++) {
    for (j = jj; j < jj + block/2; j++) {
        tmp[j - jj]       = B[i][j + block/2];   /* 取出暂存值 */
        B[i][j + block/2] = A[j + block/2][i];   /* 左下 -> 右上 */
    }
    for (j = jj; j < jj + block/2; j++)
        B[i + block/2][j] = tmp[j - jj];         /* 暂存值 -> 左下 */
}
for (i = ii + block/2; i < ii + block; i++)
    for (j = jj + block/2; j < jj + block; j++)
        B[i][j] = A[j][i];                       /* 右下 */
```

对角块同样用 3.2 的错位暂存技巧。

== 3.4 61×67：14×3 分块

该尺寸行列都不是 8 的倍数（A 为 67×61），对行以 14、对列以 3 分块并加边界判断：

```c
for (ii = 0; ii < N; ii += 14)
    for (jj = 0; jj < M; jj += 3)
        for (i = ii; i < N && i < ii + 14; i++)
            for (j = jj; j < M && j < jj + 3; j++)
                B[j][i] = A[i][j];
```

14×3 是结合该矩阵的窄边与 1KB 容量比较后得到的形状：行方向 14 行可让 A 的一小段列带同时驻留，列方向取 3 则尽量减少写入 B 所涉及的行数。

== 3.5 运行效果

`./test-trans` 汇总如下（`func 0` 为正式提交的 `transpose_submit`）：

```text
=== 32x32 ===            func 0: misses:286    func 1(naive): 1184   func 2(Blocking 8): 344
=== 64x64 ===            func 0: misses:1142   func 2(Blocking 8): 4724
=== 61x67 ===            func 0: misses:1884   func 2(Blocking 8): 2119
```

三种规模分别达到 286 / 1142 / 1884 次 miss，均获满分（满分线分别为 ≤300 / ≤1300 / ≤2000）。

= 四、Part C：矩阵乘法

== 4.1 实现：8×8 分块 + 寄存器累加

A、B、C 各 32×32，共 12KB = 12 倍缓存容量。朴素 i-j-k 写法沿行读 A、却沿列读 B（相邻元素相隔 4 个块），取进的块往往只用一次就被冲突替换，实测高达 35 908 次 miss。分块可提高复用，但仍需处理冲突。`mul_submit` 先清零 C，再按 ii、kk、jj 三层分块（行块 8、kk 块 2、列块 8）：

```c
for (ii = 0; ii < N; ii += 8)
    for (kk = 0; kk < N; kk += 2)
        for (jj = 0; jj < N; jj += 8)
            for (i = ii; i < ii + 8; i++) {
                for (k = kk; k < kk + 2; k++)
                    tmp2[k - kk] = A[i][k];                 /* A 元素进寄存器 */
                for (k = kk; k < kk + 2; k++) {
                    for (j = jj; j < jj + 8; j++)
                        tmp[j - jj] = tmp2[k - kk] * B[k][j];
                    for (j = jj; j < jj + 8; j++)
                        C[i][j] += tmp[j - jj];             /* C 一行只写回一次 */
                }
            }
```

内层固定 `(i, k)` 对 $j$ 连续累加：`B[k][j]` 沿行读，一块用满 8 次；`A[i][k]` 存入 `tmp2[2]` 避免重复访问；C 的一行先累加在 `tmp[8]` 再整体写回，大幅减少对 C 的读写。

== 4.2 一个额外的对照：就地转置 B 的“违规”做法

朴素写法对 B 是*沿列*访问，冲突严重。于是可以先把 B *就地转置*，使“对原 B 的列访问”变成“对转置后 B 的行访问”，再做乘法；乘完再把 B 逆变换还原。`illegal` 正是这么做的：分块转置 B → 把 B 的列按块循环错位 `block` 位（避免转置后的 B 与 A、C 冲突）→ 主循环 `C[i][j] += A[i][k] * B[j][(k + N - block) % N]` → 逆错位、逆转置还原 B。

它之所以叫“违规”，是因为题目明确禁止修改 B。但它把 B 完整还原后才返回，评测对 A、B 的检查最终通过，因此*能拿到合法分数*——这提醒我们：评测检查的是矩阵的终值，而计算过程中拿 B 当草稿纸在规则上是不允许的。

实测该做法为 *3936* 次 miss，并*不优于*合法的 `mul_submit`（3722）：转置与还原 B 本身要付出额外访存，抵消了列访问变行访问带来的收益。

== 4.3 运行效果

```text
func 0 (Multiply submission):    misses:3722
func 1 (Simple i-j-k multiply):  misses:35908
func 2 (My mul):                 misses:25012
func 3 (Illegal, 转置 B):        misses:3936
```

合法实现 3722 次 miss，低于满分线 ≤3999，得 25 / 25 分。

= 五、Bonus：缓存逆向

未知缓存满足 $b in [3,7]$、$s in [1,9]$、$E in \{1,2,3,4,5,6,8,12,16\}$，替换策略为 LRU / FIFO / RANDOM 之一，写分配为 0 或 1。

== 5.1 块偏移 b

读入含地址 0 的块后，顺序读 $2^0, 2^1, ...$，第一个落在另一个块里的地址必然缺失：

```c
cache_flush();
cache_load(0);
for (; b < 31 && cache_load(1u << b); b++);
```

块覆盖 $[0, 2^B)$，地址 $2^b$ 属于该块当且仅当 $b < B$，故第一次缺失发生在 $b = B$。

== 5.2 相联度 E

把不同标记编码进地址高位（第 31、30 … 位）。由于 $b + s <= 16 < 28$，这些位一定是标记位，于是所有这样的地址都在*第 0 组*。对候选 $E$，依次向第 0 组放入 $E + 1$ 个不同块再回读前 $E$ 个：

```c
cache_flush();
for (; E <= 16; E++) {
    uint32_t addr = 0;
    for (int i = 0; (1 << i) <= E; i++)              /* 把 E 的位放到地址高位 */
        if ((E >> i) & 1) addr |= (1u << (31 - i));
    cache_load(addr);
    for (int e = 0; e < E; e++) {
        addr = 0;
        for (int i = 0; (1 << i) <= e; i++)
            if ((e >> i) & 1) addr |= (1u << (31 - i));
        if (!cache_load(addr)) goto Found_E;         /* 被换出则缺失 */
    }
}
Found_E:;
```

若 $E + 1 <= E_"true"$ 则全部命中；若 $E + 1 > E_"true"$，放入溢出的块时会换出最久未用者（属于前 $E$ 个之一），回读它必然缺失。故第一个回读失败的候选就是真实 $E$。

== 5.3 组索引 s

组索引位是第 $b, b+1, ..., b+s-1$ 位，第 $b + s$ 位是标记最低位。先在*第 0 组*放 $E$ 个不同块，再对候选 $s$ 用第 $b + s$ 位当“偏移”放 $E$ 个块并回读最初的块：

```c
cache_flush();
for (int i = 0; i < E; i++) {          /* 组 0 放入 E 个块 */
    uint32_t addr = 0;
    for (int j = 0; (1 << j) <= i; j++)
        if ((i >> j) & 1) addr |= (1u << (31 - j));
    cache_load(addr);
}
for (;; s++) {
    for (int i = 0; i < E; i++) {
        uint32_t addr = 1u << (b + s);          /* 把第 (b+s) 位当偏移 */
        for (int j = 0; (1 << j) <= i; j++)
            if ((i >> j) & 1) addr |= (1u << (31 - j));
        cache_load(addr);
    }
    for (int e = 0; e < E; e++) {
        uint32_t addr = 0;
        for (int i = 0; (1 << i) <= e; i++)
            if ((e >> i) & 1) addr |= (1u << (31 - i));
        if (!cache_load(addr)) goto Found_s;        /* 回读最初的 E 个块 */
    }
}
Found_s:;
```

当候选 $s < s_"true"$ 时，第 $b + s$ 位仍是组索引位，探测块落到第 $2^s$ 组，与最初的块不同组，回读全命中；当 $s = s_"true"$ 时该位变成标记位，探测块回到第 0 组，组内共需 $2E$ 个块而远超容量 $E$，探测中就会换出最初的块，回读缺失退出。故第一个失败的候选就是真实 $s$。

== 5.4 替换策略

把访问限制在单个组内，则命中/缺失完全由替换策略决定。用随机地址序列同时模拟 LRU 与 FIFO，与真实结果对比，谁始终一致就是谁，两者都被推翻即为 RANDOM：

```c
cache_flush();  srand(1231);
for (uint32_t tick = 1; tick <= 12345; tick++) {
    uint32_t addr = (game() % (E * 2)) << (s + b);   /* 组 0 内的随机块 */
    /* ... 模拟 LRU（命中刷新、缺失换最久未用）与 FIFO（命中不动、缺失换最早调入） ... */
    uint32_t res = (uint32_t)cache_load(addr);
    if (res != lru_result)  is_lru  = 0;
    if (res != fifo_result) is_fifo = 0;
    if (is_lru == 0 && is_fifo == 0) break;
}
policy = is_lru ? POLICY_LRU : (is_fifo ? POLICY_FIFO : POLICY_RANDOM);
```

地址形如 `(game() % (2E)) << (s + b)`，组索引位恒为 0，故全部落在第 0 组，只涉及 $2E$ 个块——恰好略多于组容量，保证持续发生替换。

*误判 RANDOM 的概率估计。* 若真实策略是 RANDOM，要把它错判为 LRU（或 FIFO），其命中和缺失必须在这 $T = 12345$ 次探测中全程表现得与确定性策略一模一样。缓存填满后每次缺失，RANDOM 选出的牺牲行恰好等于确定性策略应选的行，概率至多 $1/E$；一旦选得不同，两种策略的驻留集就出现分歧，而此后每次探测有至少 $1/E$ 的概率访问到“分歧块”（$2E$ 个块中有 2 个）从而立刻暴露差异。于是“$T$ 次全程不露馅”的概率上界为

$ (1 - 1/E)^T <= e^(-T/E) <= e^(-12345/16) < 10^(-335) $

（对 $E >= 2$ 成立，$E = 1$ 时不评策略）。这是远比“可观测宇宙中的原子数”还小的量级，因此把 RANDOM 误判为 LRU/FIFO 实际上不可能发生；这也解释了实测中 RANDOM 缓存只需几十次探测就退出循环。

== 5.5 写分配

只需两次探测：

```c
cache_flush();
cache_store(0);              /* 写缺失 */
if (cache_load(0)) wa = 1;   /* 写缺失调入了块 */
else               wa = 0;   /* 写缺失不改变缓存 */
```

题目对写缺失的两种语义正是“调入该块”与“缓存不变”，这两次探测恰好区分二者。

== 5.6 LRU 与 FIFO 的分歧示例（$E = 4$）

取同一组内 5 个不同块，访问序列 `A B C D A E A`：前 4 次填满 4 行，第 5 次访问 A 命中。第 6 次访问 E 缺失时，*LRU 换出最久未用的 B*，而 *FIFO 换出最早调入的 A*。于是第 7 次再访问 A：LRU 命中，FIFO 缺失——两种策略的观测结果首次不同。

#v(0.2em)
#align(center)[
  #table(
    columns: (auto, auto, auto, auto, auto, auto, auto, auto),
    inset: 5pt,
    align: (center, center, center, center, center, center, center, center),
    stroke: 0.4pt,
    table.header([步骤], [1], [2], [3], [4], [5], [6], [7]),
    [地址], [A], [B], [C], [D], [A], [E], [A],
    [LRU], [M], [M], [M], [M], [H], [M，换 B], [H],
    [FIFO], [M], [M], [M], [M], [H], [M，换 A], [M],
  )
]
#v(0.15em)
#align(center)[#text(size: 9.5pt)[M = 缺失，H = 命中；“M，换 X”表示该次缺失并换出块 X。]]

== 5.7 运行效果

`./test-solver` 的 8 个练习缓存全部答对：

```text
slot cache                            answer                             probes  result
0    b=4 s=9 E=4  LRU    wa=0         b=4 s=9 E=4  LRU    wa=0            12449  ok
1    b=6 s=6 E=12 LRU    wa=1         b=6 s=6 E=12 LRU    wa=1            12615  ok
2    b=7 s=7 E=6  FIFO   wa=1         b=7 s=7 E=6  FIFO   wa=1            12476  ok
3    b=3 s=1 E=2  FIFO   wa=0         b=3 s=1 E=2  FIFO   wa=0            12366  ok
4    b=7 s=9 E=8  RANDOM wa=1         b=7 s=9 E=8  RANDOM wa=1              239  ok
5    b=6 s=2 E=3  RANDOM wa=0         b=6 s=2 E=3  RANDOM wa=0               42  ok
6    b=7 s=6 E=1  -      wa=0         b=7 s=6 E=1  -      wa=0               29  ok
7    b=3 s=4 E=1  -      wa=1         b=3 s=4 E=1  -      wa=1               21  ok
Geometry (b, s, E) right: 8/8      Write-allocate right: 8/8      Policy right (E>1): 6/6
```

探测次数远小于上限 1 000 000（LRU / FIFO 约 1.2 万次，RANDOM 与直接映射仅数十次），Bonus 满分 10 / 10。

= 六、总结

- *Part A*：拆分移位安全提取 64 位地址的组索引与标记，用递增计数器实现 LRU，命中/缺失/替换与参考模拟器逐条一致（27/27）。
- *Part B*：以分块为核心，用“错位暂存 + 末尾 XOR 交换”消除直接映射下的对角冲突；64×64 再用 4×4 子块与寄存器中转。三种规模达 286 / 1142 / 1884 次 miss，均满分。
- *Part C*：8×8 分块，配合寄存器缓存 A 元素、C 一行先累加再写回，把 35 908 次 miss 降到 3722；并分析了“就地转置 B”的违规对照（3936 次，并不更优）。
- *Bonus*：用巧妙的探测序列分别求出 $b$、$s$、$E$，用单组随机序列 + LRU/FIFO 模拟区分策略（误判 RANDOM 的概率小于 $10^(-335)$），用两次探测判定写分配，8 个缓存全对。

最终总分 *110.000 / 110.000*。
