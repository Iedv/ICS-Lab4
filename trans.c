/*
 * trans.c - Matrix transpose B = A^T
 *
 * Each transpose function must have a prototype of the form:
 * void trans(int M, int N, int A[N][M], int B[M][N]);
 *
 * A transpose function is evaluated by counting the number of misses
 * on a 1KB direct mapped cache with a block size of 32 bytes.
 */
#include <stdio.h>
#include "cachelab.h"

int is_transpose(int M, int N, int A[N][M], int B[M][N]);

/*
 * transpose_submit - This is the solution transpose function that you
 *     will be graded on for Part B of the assignment. Do not change
 *     the description string "Transpose submission", as the driver
 *     searches for that string to identify the transpose function to
 *     be graded.
 */
// char transpose_submit_desc[] = "Transpose submission_";
char transpose_submit_desc[] = "Transpose submission";
void transpose_submit(int M, int N, int A[N][M], int B[M][N])
{
    int ii, jj, i, j;
    int block = 8;
    int tmp[4];

    if (N == 32 && M == 32) {
        for (ii = 0; ii < N; ii += block) {
            for (jj = 0; jj < M; jj += block) {
                for (i = ii; i < N && i < ii + block; i++) {
                    for (j = jj; j < M && j < jj + block; j++) {
                        if (ii != jj) {
                            B[j][i] = A[i][j];
                        } else {
                            B[(j + block) % M][(i + block) % N] = A[i][j];
                        }
                    }
                }
            }
        }

        for (ii = 0; ii + block < N; ii += block) {
            for (i = ii; i < N && i < ii + block; i++) {
                for (j = ii; j < M && j < ii + block; j++) {
                    B[(j + block) % M][(i + block) % N] ^= B[j][i] ^= B[(j + block) % M][(i + block) % N] ^= B[j][i];
                }
            }
        }
    } else if (N == 64 && M == 64) {
        for (ii = 0; ii < N; ii += block) {
            for (jj = 0; jj < M; jj += block) {
                if (ii != jj) {
                    for (i = ii; i < ii + block / 2; i++) {
                        for (j = jj; j < jj + block / 2; j++) {
                            B[i][j] = A[j][i];
                            B[i][j + block / 2] = A[j][i + block / 2];
                        }
                    }
                    for (i = ii; i < ii + block / 2; i++) {
                        for (j = jj; j < jj + block / 2; j++) {
                            tmp[j - jj] = B[i][j + block / 2];
                            B[i][j + block / 2] = A[j + block / 2][i];
                        }
                        for (j = jj; j < jj + block / 2; j++) {
                            B[i + block / 2][j] = tmp[j - jj];
                        }
                    }
                    for (i = ii + block / 2; i < ii + block; i++) {
                        for (j = jj + block / 2; j < jj + block; j++) {
                            B[i][j] = A[j][i];
                        }
                    }
                } else {
                    for (i = ii; i < ii + block / 2; i++) {
                        for (j = jj; j < jj + block / 2; j++) {
                            B[(i + block) % M][(j + block) % N] = A[j][i];
                            B[(i + block) % M][(j + block + block / 2) % N] = A[j][i + block / 2];
                        }
                    }
                    for (i = ii; i < ii + block / 2; i++) {
                        for (j = jj; j < jj + block / 2; j++) {
                            tmp[j - jj] = B[(i + block) % M][(j + block + block / 2) % N];
                            B[(i + block) % M][(j + block + block / 2) % N] = A[j + block / 2][i];
                        }
                        for (j = jj; j < jj + block / 2; j++) {
                            B[(i + block + block / 2) % M][(j + block) % N] = tmp[j - jj];
                        }
                    }
                    for (i = ii + block / 2; i < ii + block; i++) {
                        for (j = jj + block / 2; j < jj + block; j++) {
                            B[(i + block) % M][(j + block) % N] = A[j][i];
                        }
                    }
                }
            }
        }

        for (ii = 0; ii + block < N; ii += block) {
            for (j = ii; j < M && j < ii + block; j++) {
                for (i = ii; i < N && i < ii + block; i++) {
                    B[(j + block) % M][(i + block) % N] ^= B[j][i] ^= B[(j + block) % M][(i + block) % N] ^= B[j][i];
                }
            }
        }
    } else if (N == 67 && M == 61) {
        for (ii = 0; ii < N; ii += 14) {
            for (jj = 0; jj < M; jj += 3) {
                for (i = ii; i < N && i < ii + 14; i++) {
                    for (j = jj; j < M && j < jj + 3; j++) {
                        B[j][i] = A[i][j];
                    }
                }
            }
        }
    } else {
        for (ii = 0; ii < N; ii += block) {
            for (jj = 0; jj < M; jj += block) {
                for (i = ii; i < N && i < ii + block; i++) {
                    for (j = jj; j < M && j < jj + block; j++) {
                        B[j][i] = A[i][j];
                    }
                }
            }
        }
    }

    
    
}

/*
 * You can define additional transpose functions below. We've defined
 * a simple one below to help you get started.
 */

/*
 * trans - A simple baseline transpose function, not optimized for the cache.
 */
char trans_desc[] = "Simple row-wise scan transpose";
void trans(int M, int N, int A[N][M], int B[M][N])
{
    int i, j, tmp;

    for (i = 0; i < N; i++) {
        for (j = 0; j < M; j++) {
            tmp = A[i][j];
            B[j][i] = tmp;
        }
    }

}

/*
 * blocking - A simple baseline transpose function, optimized with blocking.
 */
char blocking_desc[] = "Blocking 8";
void blocking(int M, int N, int A[N][M], int B[M][N])
{
    int ii, jj, i, j;
    int block = 8;

    for (ii = 0; ii < N; ii += block) {
        for (jj = 0; jj < M; jj += block) {
            for (i = ii; i < N && i < ii + block; i++) {
                for (j = jj; j < M && j < jj + block; j++) {
                    B[j][i] = A[i][j];
                }
            }
        }
    }
}

/*
 * solve1 - Good solution for subtask 1 (32*32)
 */
char solve1_desc[] = "Solution 1";
void solve1(int M, int N, int A[N][M], int B[M][N])
{
    int ii, jj, i, j;
    int block = 8;

    for (ii = 0; ii < N; ii += block) {
        for (jj = 0; jj < M; jj += block) {
            for (i = ii; i < N && i < ii + block; i++) {
                for (j = jj; j < M && j < jj + block; j++) {
                    if (ii != jj) {
                        B[j][i] = A[i][j];
                    } else {
                        B[(j + block) % M][(i + block) % N] = A[i][j];
                    }
                }
            }
        }
    }

    for (ii = 0; ii + block < N; ii += block) {
        for (i = ii; i < N && i < ii + block; i++) {
            for (j = ii; j < M && j < ii + block; j++) {
                B[(j + block) % M][(i + block) % N] ^= B[j][i] ^= B[(j + block) % M][(i + block) % N] ^= B[j][i];
            }
        }
    }
}

/*
 * solve2 - Good solution for subtask 2 (64*64)
 */
char solve2_desc[] = "Solution 2";
void solve2(int M, int N, int A[N][M], int B[M][N])
{
    int ii, jj, i, j;
    int block = 8;

    int tmp[4];

    for (ii = 0; ii < N; ii += block) {
        for (jj = 0; jj < M; jj += block) {
            if (ii != jj) {
                for (i = ii; i < ii + block / 2; i++) {
                    for (j = jj; j < jj + block / 2; j++) {
                        B[i][j] = A[j][i];
                        B[i][j + block / 2] = A[j][i + block / 2];
                    }
                }
                for (i = ii; i < ii + block / 2; i++) {
                    for (j = jj; j < jj + block / 2; j++) {
                        tmp[j - jj] = B[i][j + block / 2];
                        B[i][j + block / 2] = A[j + block / 2][i];
                    }
                    for (j = jj; j < jj + block / 2; j++) {
                        B[i + block / 2][j] = tmp[j - jj];
                    }
                }
                for (i = ii + block / 2; i < ii + block; i++) {
                    for (j = jj + block / 2; j < jj + block; j++) {
                        B[i][j] = A[j][i];
                    }
                }
            } else {
                for (i = ii; i < ii + block / 2; i++) {
                    for (j = jj; j < jj + block / 2; j++) {
                        B[(i + block) % M][(j + block) % N] = A[j][i];
                        B[(i + block) % M][(j + block + block / 2) % N] = A[j][i + block / 2];
                    }
                }
                for (i = ii; i < ii + block / 2; i++) {
                    for (j = jj; j < jj + block / 2; j++) {
                        tmp[j - jj] = B[(i + block) % M][(j + block + block / 2) % N];
                        B[(i + block) % M][(j + block + block / 2) % N] = A[j + block / 2][i];
                    }
                    for (j = jj; j < jj + block / 2; j++) {
                        B[(i + block + block / 2) % M][(j + block) % N] = tmp[j - jj];
                    }
                }
                for (i = ii + block / 2; i < ii + block; i++) {
                    for (j = jj + block / 2; j < jj + block; j++) {
                        B[(i + block) % M][(j + block) % N] = A[j][i];
                    }
                }
            }
        }
    }

    for (ii = 0; ii + block < N; ii += block) {
        for (j = ii; j < M && j < ii + block; j++) {
            for (i = ii; i < N && i < ii + block; i++) {
                B[(j + block) % M][(i + block) % N] ^= B[j][i] ^= B[(j + block) % M][(i + block) % N] ^= B[j][i];
            }
        }
    }
}

/*
 * solve3 - Good solution for subtask 3 (61*67)
 */
char solve3_desc[] = "Solution 3";
void solve3(int M, int N, int A[N][M], int B[M][N])
{
    int ii, jj, i, j;
    int block = 14, block2 = 3;

    for (ii = 0; ii < N; ii += block) {
        for (jj = 0; jj < M; jj += block2) {
            for (i = ii; i < N && i < ii + block; i++) {
                for (j = jj; j < M && j < jj + block2; j++) {
                    B[j][i] = A[i][j];
                }
            }
        }
    }

    // int tmp[4];

    // for (ii = 0; ii < M; ii += block) {
    //     for (jj = 0; jj < N; jj += block) {
    //         if (ii + block <= M && jj + block <= N) {
    //             for (i = ii; i < ii + block / 2; i++) {
    //                 for (j = jj; j < jj + block / 2; j++) {
    //                     B[i][j] = A[j][i];
    //                     B[i][j + block / 2] = A[j][i + block / 2];
    //                 }
    //             }
    //             for (i = ii; i < ii + block / 2; i++) {
    //                 for (j = jj; j < jj + block / 2; j++) {
    //                     tmp[j - jj] = B[i][j + block / 2];
    //                     B[i][j + block / 2] = A[j + block / 2][i];
    //                 }
    //                 for (j = jj; j < jj + block / 2; j++) {
    //                     B[i + block / 2][j] = tmp[j - jj];
    //                 }
    //             }
    //             for (i = ii + block / 2; i < ii + block; i++) {
    //                 for (j = jj + block / 2; j < jj + block; j++) {
    //                     B[i][j] = A[j][i];
    //                 }
    //             }
    //         } else {
    //             for (i = ii; i < ii + block && i < M; i++) {
    //                 for (j = jj; j < jj + block && j < N; j++) {
    //                     B[i][j] = A[j][i];
    //                 }
    //             }
    //         }
    //     }
    // }
}

/*
 * registerFunctions - This function registers your transpose
 *     functions with the driver.  At runtime, the driver will
 *     evaluate each of the registered functions and summarize their
 *     performance. This is a handy way to experiment with different
 *     transpose strategies.
 */
void registerFunctions()
{
    /* Register your solution function */
    registerTransFunction(transpose_submit, transpose_submit_desc);

    /* Register any additional transpose functions */
    registerTransFunction(trans, trans_desc);
    registerTransFunction(blocking, blocking_desc);
    registerTransFunction(solve1, solve1_desc);
    registerTransFunction(solve2, solve2_desc);
    registerTransFunction(solve3, solve3_desc);

}

/*
 * is_transpose - This helper function checks if B is the transpose of
 *     A. You can check the correctness of your transpose by calling
 *     it before returning from the transpose function.
 */
int is_transpose(int M, int N, int A[N][M], int B[M][N])
{
    int i, j;

    for (i = 0; i < N; i++) {
        for (j = 0; j < M; ++j) {
            if (A[i][j] != B[j][i]) {
                return 0;
            }
        }
    }
    return 1;
}

