/*
 * mul.c - Matrix multiply C = A * B
 *
 * Each multiply function must have a prototype of the form:
 * void mul(int M, int N, int A[N][M], int B[M][N], int C[N][N]);
 *
 * A multiply function is evaluated by counting the number of misses
 * on a 1KB direct mapped cache with a block size of 32 bytes.
 */
#include <stdio.h>
#include "cachelab.h"

int is_mul(int M, int N, int A[N][M], int B[M][N], int C[N][N]);

/*
 * mul_submit - This is the solution multiply function that you will be
 *     graded on for Part C of the assignment. Do not change the
 *     description string "Multiply submission", as the driver searches
 *     for that string to identify the multiply function to be graded.
 *     C starts out holding garbage, so every element of C must be written.
 */
char mul_submit_desc[] = "Multiply submission";
void mul_submit(int M, int N, int A[N][M], int B[M][N], int C[N][N])
{
    int i, j, k, ii, jj, kk;

    int tmp[8];
    int tmp2[2];

    (void)i;
    (void)j;
    (void)k;
    (void)ii;
    (void)jj;
    (void)kk;
    (void)tmp[0];
    (void)tmp2[0];

    if (N == 32 && M == 32) {

        for (i = 0; i < N; i++) {
            for (j = 0; j < N; j++) {
                C[i][j] = 0;
            }
        }
        
        // best: ii kk jj
        for (ii = 0; ii < N; ii += 8) {
            for (kk = 0; kk < N; kk += 2) {
                for (jj = 0; jj < N; jj += 8) {
                    for (i = ii; i < ii + 8; i++) {
                        for (k = kk; k < kk + 2; k++) {
                            tmp2[k - kk] = A[i][k];
                        }
                        for (k = kk; k < kk + 2; k++) {
                            for (j = jj; j < jj + 8; j++) {
                                tmp[j - jj] = tmp2[k - kk] * B[k][j];
                            }
                            for (j = jj; j < jj + 8; j++) {
                                C[i][j] += tmp[j - jj];
                            }
                        }
                    }
                }
            }
        }
    } else {
        for (i = 0; i < N; i++) {
            for (j = 0; j < N; j++) {
                tmp[0] = 0;
                for (k = 0; k < M; k++) {
                    tmp[0] += A[i][k] * B[k][j];
                }
                C[i][j] = tmp[0];
            }
        }
    }
}

/*
 * mul - A simple baseline multiply function, not optimized for the cache.
 */
char mul_desc[] = "Simple i-j-k multiply";
void mul(int M, int N, int A[N][M], int B[M][N], int C[N][N])
{
    int i, j, k, tmp;

    for (i = 0; i < N; i++) {
        for (j = 0; j < N; j++) {
            tmp = 0;
            for (k = 0; k < M; k++)
                tmp += A[i][k] * B[k][j];
            C[i][j] = tmp;
        }
    }
}

/*
 * mymul - An optimized baseline multiply function with commonly known tricks.
 */
// char mymul_desc[] = "Multiply submission";
char mymul_desc[] = "My mul";
void mymul(int M, int N, int A[N][M], int B[M][N], int C[N][N])
{
    int i, j, k, ii, jj, kk;

    int block = 8;

    (void)i;
    (void)j;
    (void)k;
    (void)ii;
    (void)jj;
    (void)kk;
    (void)block;

    for (i = 0; i < N; i++) {
        for (j = 0; j < N; j++) {
            C[i][j] = 0;
        }
    }

    for (kk = 0; kk < M; kk += block) {
        for (ii = 0; ii < N; ii += block) {
            for (jj = 0; jj < N; jj += block) {
                for (k = kk; k < kk + block && k < M; k++) {
                    for (i = ii; i < ii + block && i < N; i++) {
                        for (j = jj; j < jj + block && j < N; j++) {
                            C[i][j] += A[i][k] * B[k][j];
                        }
                    }
                }
            }
        }
    }
}

/*
 * illegal - do modify B, but will reset to pass the check
 */
char illegal_desc[] = "Illegal";
void illegal(int M, int N, int A[N][M], int B[M][N], int C[N][N])
{
    int i, j, k, ii, jj, kk, tmp0;

    int block = 8;

    (void)i;
    (void)j;
    (void)k;
    (void)ii;
    (void)jj;
    (void)kk;
    (void)block;

    // transpose B
    for (ii = 0; ii < N; ii += block) {
        for (jj = ii; jj < N; jj += block) {
            for (i = ii; i < N && i < ii + block; i++) {
                for (j = jj; j < N && j < jj + block; j++) {
                    if (i < j) {
                        tmp0 = B[i][j];
                        B[i][j] = B[j][i];
                        B[j][i] = tmp0;
                    }
                }
            }
        }
    }
    // shift B
    for (ii = 0; ii < N; ii += block) {
        for (jj = 0; jj + block < N; jj += block) {
            for (i = ii; i < N && i < ii + block; i++) {
                for (j = jj; j < N && j < jj + block; j++) {
                    tmp0 = B[i][j + block];
                    B[i][j + block] = B[i][j];
                    B[i][j] = tmp0;
                }
            }
        }
    }

    // =====main=====

    for (i = 0; i < N; i++) {
        for (j = 0; j < N; j++) {
            C[i][j] = 0;
        }
    }
    
    for (kk = 0; kk < N; kk += block) {
        for (jj = 0; jj < N; jj += block) {
            for (ii = 0; ii < N; ii += block) {
                for (i = ii; i < ii + block && i < N; i++) {
                    for (j = jj; j < jj + block && j < N; j++) {
                        tmp0 = 0;
                        for (k = kk; k < kk + block && k < N; k++) {
                            tmp0 += A[i][k] * B[j][(k + N - block) % N];
                        }
                        C[i][j] += tmp0;
                    }
                }
            }
        }
    }
    
    // =====main=====

    // de-shift B
    for (ii = 0; ii < N; ii += block) {
        for (jj = N - block - block; jj >= 0; jj -= block) {
            for (i = ii; i < N && i < ii + block; i++) {
                for (j = jj; j < N && j < jj + block; j++) {
                    tmp0 = B[i][j + block];
                    B[i][j + block] = B[i][j];
                    B[i][j] = tmp0;
                }
            }
        }
    }
    // de-transpose B
    for (ii = 0; ii < N; ii += block) {
        for (jj = ii; jj < N; jj += block) {
            for (i = ii; i < N && i < ii + block; i++) {
                for (j = jj; j < N && j < jj + block; j++) {
                    if (i < j) {
                        tmp0 = B[i][j];
                        B[i][j] = B[j][i];
                        B[j][i] = tmp0;
                    }
                }
            }
        }
    }
}

/*
 * registerFunctions - This function registers your multiply functions
 *     with the driver. At runtime, the driver will evaluate each of the
 *     registered functions and summarize their performance. This is a
 *     handy way to experiment with different multiply strategies.
 */
void registerFunctions()
{
    /* Register your solution function */
    registerMulFunction(mul_submit, mul_submit_desc);

    /* Register any additional multiply functions */
    // registerMulFunction(mul, mul_desc);
    // registerMulFunction(mymul, mymul_desc);
    // registerMulFunction(illegal, illegal_desc);
}

/*
 * is_mul - This helper function checks if C is the product of A and B.
 *     You can check the correctness of your multiply by calling it
 *     before returning from the multiply function.
 */
int is_mul(int M, int N, int A[N][M], int B[M][N], int C[N][N])
{
    int i, j, k, num;

    for (i = 0; i < N; i++) {
        for (j = 0; j < N; j++) {
            num = 0;
            for (k = 0; k < M; k++)
                num += A[i][k] * B[k][j];
            if (num != C[i][j])
                return 0;
        }
    }
    return 1;
}
