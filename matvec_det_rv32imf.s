# RISC-V Assembly (RV32IMF)
# Goal: Compute Y = A*X, compute det(A) using Gaussian elimination with partial
# pivoting, compare sum(Y) with det(A), and print results.

#-------------------------------------------------------------------------------
# Data Section
#-------------------------------------------------------------------------------
.data
# Helper constants for floating-point operations
# These are used to initialize or reset floating-point registers to known values
float_one:   .float  1.0        # used as multiplicative identity when computing determinant
float_zero:  .float  0.0        # used to zero-out sums and accumulators

N:           .word   6          # matrix/vector dimension (6x6 matrix)

# Matrix A (row-major ordering). Each row has N floats, and rows are laid out
# sequentially. Address of A points to the first element A[0][0].
A:
.float  1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 
	    2.0, 1.0, 2.0, 1.0, 2.0, 1.0, 
	    3.0, 0.0, 1.0, 2.0, 1.0, 0.0, 
	    1.0, 2.0, 3.0, 4.0, 3.0, 2.0, 
	    2.0, 1.0, 0.0, 1.0, 2.0, 1.0, 
	    1.0, 3.0, 2.0, 4.0, 1.0, 5.0 


# Vector X
X:
.float  1 2 3 4 5 6


# Vector Y � space reserved for N floats (6 * 4 = 24 bytes). After matvec, Y
# will contain the result vector.
Y:           .space  24

# Result storage for determinant (float) and an integer flag for comparison
det_result:  .float  0.0
comparison_flag: .word 0

# ---- Print strings ----
# Small strings used to print nice messages. These are passed to the ecall
# print string service (a7=4) with a0 = address of string.
s_hdr_y:       .asciz "Matrix�Vector Result Y: ["
s_comma_sp:    .asciz ", "
s_close_br:    .asciz "]\n"
s_hdr_det:     .asciz "Determinant Computation: "
s_nl:          .asciz "\n"
s_hdr_cmp1:    .asciz "Comparison: Sum(Y) = "
s_arrow:       .asciz " -> Sum(Y) "
s_lt:          .asciz "<"
s_gt:          .asciz ">"
s_eq:          .asciz "="
s_mid:         .asciz " det(A) -> comparison_flag = "

#-------------------------------------------------------------------------------
# Text Section (Program Code)
#-------------------------------------------------------------------------------
.text
.globl main

#-------------------------------------------------------------------------------
# MAIN: Main execution flow
# High-level steps:
#  1) Load N
#  2) Compute Y = A * X using matvec_mul
#  3) Print Y
#  4) Compute det(A) using det_approx (Gaussian elimination)
#  5) Print det(A)
#  6) Compare sum(Y) with det(A) and print comparison + flag
#-------------------------------------------------------------------------------
main:
    # Load N from memory into s0 (callee-saved register used as 'N')
    la t0, N               # t0 = address of N
    lw s0, 0(t0)           # s0 = N (6)

    # 1) Y = A * X
    # Pass pointers: a0 = &A, a1 = &X, a2 = &Y, a3 = N and call subroutine
    la a0, A               # a0 <- base address of matrix A
    la a1, X               # a1 <- base address of vector X
    la a2, Y               # a2 <- base address of vector Y (destination)
    mv a3, s0              # a3 <- N
    call matvec_mul        # computes Y in memory

    # ---- Print Y ----
    # Print header string "Matrix�Vector Result Y: ["
    la a0, s_hdr_y
    li a7, 4               # ecall print string
    ecall

    li t1, 0               # t1 = loop index i = 0
print_y_loop:
    bge t1, s0, print_y_end   # if i >= N go to end

    # load Y[i] and print it as a float
    slli t2, t1, 2         # offset in bytes = i * 4 (sizeof float)
    la   a4, Y
    add  a4, a4, t2        # a4 = &Y[i]
    flw  fa0, 0(a4)        # load float Y[i] into fa0 (argument for ecall float)
    li   a7, 2             # ecall code 2 = print float
    ecall

    addi t1, t1, 1        # i++
    blt  t1, s0, print_y_comma   # if i < N print comma (we printed element i-1)
    j    print_y_loop
print_y_comma:
    la a0, s_comma_sp
    li a7, 4
    ecall
    j print_y_loop

print_y_end:
    la a0, s_close_br      # print "]\n"
    li a7, 4
    ecall

    # 2) det(A)
    # Prepare arguments and call det_approx: a0=&A, a1=N, a2=&det_result
    la a0, A
    mv a1, s0
    la a2, det_result
    call det_approx

    # ---- Print det(A) ----
    la a0, s_hdr_det        # print header
    li a7, 4
    ecall
    la   t0, det_result
    flw  fa0, 0(t0)         # load computed determinant into fa0
    li   a7, 2              # print float
    ecall
    la a0, s_nl
    li a7, 4
    ecall

    # 3) comparison_flag (and also print the comparison nicely)
    # Call compare_sum_det(Y, N, &det_result, &comparison_flag)
    la a0, Y
    mv a1, s0
    la a2, det_result
    la a3, comparison_flag
    call compare_sum_det

    # ---- Recompute Sum(Y) just for printing ----
    # Call sum_vector to get sum(Y) in fa0
    la a0, Y
    mv a1, s0
    call sum_vector        # result returned in fa0

    # Print: "Comparison: Sum(Y) = "
    la a0, s_hdr_cmp1
    li a7, 4
    ecall

    # print sumY (float in fa0 left from sum_vector)
    li a7, 2               # print float (fa0)
    ecall

    # " -> Sum(Y) " string
    la a0, s_arrow
    li a7, 4
    ecall

    # compare to det(A) to choose symbol (we re-load det_result)
    la   t0, det_result
    flw  ft0, 0(t0)        # ft0 = det(A)
    # fa0 currently contains sumY from prior call

    # Compare floating-point values using FPU comparisons:
    # fgt.s dest, a, b    sets dest = 1 if a > b else 0
    # feq.s dest, a, b    sets dest = 1 if a == b else 0
    fgt.s t1, fa0, ft0    # t1 = (sumY > det)
    feq.s t2, fa0, ft0    # t2 = (sumY == det)

    bne t2, x0, print_eq  # if equal -> print '='
    bne t1, x0, print_gt  # else if greater -> print '>'
print_lt:
    la a0, s_lt
    li a7, 4
    ecall
    j print_rel_done
print_gt:
    la a0, s_gt
    li a7, 4
    ecall
    j print_rel_done
print_eq:
    la a0, s_eq
    li a7, 4
    ecall
print_rel_done:

    # " det(A) -> comparison_flag = "
    la a0, s_mid
    li a7, 4
    ecall

    # print integer flag (load from memory and use print integer ecall)
    la t0, comparison_flag
    lw a0, 0(t0)
    li a7, 1              # print integer
    ecall

    # newline
    la a0, s_nl
    li a7, 4
    ecall

    # Exit program (ecall 10)
    li a7, 10
    ecall

#-------------------------------------------------------------------------------
# sum_vector(a0=&vec, a1=N) -> fa0 = sum(vec[0..N-1])
# - Uses callee-saved registers to preserve state and returns total in fa0.
#-------------------------------------------------------------------------------
sum_vector:
    addi sp, sp, -8       # make stack space for saved registers
    sw ra, 4(sp)          # save return address
    sw s0, 0(sp)          # save s0 (we reuse it for N)

    mv s0, a1             # s0 = N (local copy)
    la t0, float_zero
    flw fa0, 0(t0)        # set fa0 = 0.0 (sum)
    li t1, 0              # t1 = i = 0
sv_loop:
    bge t1, s0, sv_done   # if i >= N break
    slli t2, t1, 2        # byte offset = i * 4
    add  a4, a0, t2       # a4 = &vec[i]
    flw  ft0, 0(a4)       # load vec[i]
    fadd.s fa0, fa0, ft0  # sum += vec[i]
    addi t1, t1, 1
    j sv_loop
sv_done:
    lw ra, 4(sp)          # restore ra
    lw s0, 0(sp)          # restore s0
    addi sp, sp, 8        # free stack space
    ret                   # return (sum in fa0)

#-------------------------------------------------------------------------------
# SUBROUTINE: matvec_mul
# Computes Y = A * X for an N x N matrix A and vector X. Row-major matrix.
# Arguments:
#   a0 = &A, a1 = &X, a2 = &Y, a3 = N
# Uses s1..s5 as local saved pointers/values.
#-------------------------------------------------------------------------------
matvec_mul:
    addi sp, sp, -24     # allocate stack frame to save registers
    sw ra, 20(sp)
    sw s1, 16(sp)
    sw s2, 12(sp)
    sw s3, 8(sp)
    sw s4, 4(sp)
    sw s5, 0(sp)

    mv s1, a0            # s1 = &A (base pointer to matrix)
    mv s2, a1            # s2 = &X (base pointer to X)
    mv s3, a2            # s3 = &Y (base pointer to output Y)
    mv s4, a3            # s4 = N

    li s5, 0             # s5 = i = 0 (row index)
loop_i:
    bge s5, s4, end_loop_i   # for (i = 0; i < N; ++i)

    # sum = 0.0 (accumulator for dot product of row i)
    la t0, float_zero
    flw ft0, 0(t0)       # ft0 = 0.0

    li t1, 0             # j = 0 (column index)
loop_j:
    bge t1, s4, end_loop_j   # for (j = 0; j < N; ++j)

    # Compute address of A[i][j]
    # index = i * N + j
    mul t2, s5, s4       # t2 = i * N
    add t2, t2, t1       # t2 = i*N + j
    slli t2, t2, 2       # byte offset = (i*N + j) * 4
    add t2, s1, t2       # t2 = &A[i][j]
    flw ft1, 0(t2)       # ft1 = A[i][j]

    # Load X[j]
    slli a4, t1, 2       # offset = j * 4
    add a4, s2, a4       # a4 = &X[j]
    flw ft2, 0(a4)       # ft2 = X[j]

    fmul.s fa4, ft1, ft2 # fa4 = A[i][j] * X[j]
    fadd.s ft0, ft0, fa4 # sum += fa4

    addi t1, t1, 1       # j++
    j loop_j
end_loop_j:

    # Store sum into Y[i]
    slli t2, s5, 2       # offset = i * 4
    add t2, s3, t2       # t2 = &Y[i]
    fsw ft0, 0(t2)       # Y[i] = sum

    addi s5, s5, 1       # i++
    j loop_i
end_loop_i:
    # Restore saved registers and return
    lw ra, 20(sp)
    lw s1, 16(sp)
    lw s2, 12(sp)
    lw s3, 8(sp)
    lw s4, 4(sp)
    lw s5, 0(sp)
    addi sp, sp, 24
    ret

#-------------------------------------------------------------------------------
# SUBROUTINE: det_approx
# Computes the determinant of matrix A using Gaussian elimination with partial
# pivoting. The matrix A is modified in-place to upper triangular form.
# 
# Algorithm:
#   1. For each pivot row k:
#      - Find the row with largest absolute value in column k (partial pivoting)
#      - Swap that row with row k (if needed)
#      - Eliminate all entries below the pivot
#   2. Determinant = product of diagonal elements * (-1)^(number of swaps)
#   3. Special case: If any pivot is zero, determinant is zero (singular matrix)
#
# Arguments:
#   a0 = &A          (base address of N�N matrix, row-major)
#   a1 = N           (matrix dimension)
#   a2 = &det_result (address to store resulting determinant)
#
# Registers used:
#   s1 = &A (matrix base address)
#   s2 = N (matrix dimension)
#   s3 = &det_result (output address)
#   s4 = k (current pivot row index)
#   s5 = i (loop variable for rows)
#   s6 = j (loop variable for columns)
#   s7 = max_row (index of row with best pivot)
#   s8 = swap_count (number of row swaps performed)
#-------------------------------------------------------------------------------
det_approx:
    # === PROLOGUE: Save callee-saved registers ===
    addi sp, sp, -40     # Allocate 40 bytes on stack
    sw ra, 36(sp)        # Save return address
    sw s1, 32(sp)        # Save s1
    sw s2, 28(sp)        # Save s2
    sw s3, 24(sp)        # Save s3
    sw s4, 20(sp)        # Save s4 (pivot row k)
    sw s5, 16(sp)        # Save s5 (loop index i)
    sw s6, 12(sp)        # Save s6 (loop index j)
    sw s7, 8(sp)         # Save s7 (max_row)
    sw s8, 4(sp)         # Save s8 (swap_count)

    # === INITIALIZATION ===
    mv s1, a0            # s1 = &A (matrix base address)
    mv s2, a1            # s2 = N (dimension)
    mv s3, a2            # s3 = &det_result (where to store result)

    li s8, 0             # swap_count = 0 (track sign changes)
    li s4, 0             # k = 0 (start with first pivot row)

# === MAIN LOOP: Process each pivot row k = 0 to N-1 ===
outer_loop:
    bge s4, s2, triangulation_complete  # If k >= N, done with elimination

    # --- STEP 1: FIND BEST PIVOT (Partial Pivoting) ---
    # Search rows k through N-1 for the element with largest absolute value
    # in column k. This improves numerical stability.
    
    mv s7, s4            # max_row = k (assume current row has best pivot)

    # Load A[k][k] and compute its absolute value
    mul t1, s4, s2       # t1 = k * N
    add t1, t1, s4       # t1 = k*N + k (linear index of A[k][k])
    slli t1, t1, 2       # t1 = byte offset = (k*N + k) * 4
    add t1, s1, t1       # t1 = address of A[k][k]
    flw ft1, 0(t1)       # ft1 = A[k][k]
    fabs.s ft2, ft1      # ft2 = |A[k][k]| (best pivot magnitude so far)

    addi s5, s4, 1       # s5 = i = k+1 (start searching from next row)

# Search remaining rows for a better pivot
find_max_pivot:
    bge s5, s2, pivot_found  # If i >= N, done searching

    # Load A[i][k] and compute its absolute value
    mul t2, s5, s2       # t2 = i * N
    add t2, t2, s4       # t2 = i*N + k (linear index of A[i][k])
    slli t2, t2, 2       # t2 = byte offset
    add t2, s1, t2       # t2 = address of A[i][k]
    flw fa4, 0(t2)       # fa4 = A[i][k]
    fabs.s fa4, fa4      # fa4 = |A[i][k]|

    # Compare: Is |A[i][k]| > |A[max_row][k]|?
    fle.s a4, fa4, ft2   # a4 = 1 if fa4 <= ft2, else 0
    bnez a4, skip_max_update  # If fa4 <= ft2, skip update

    # Found a better pivot: update ft2 and max_row
    fmv.s ft2, fa4       # ft2 = fa4 (new best pivot magnitude)
    mv s7, s5            # max_row = i (row with best pivot)

skip_max_update:
    addi s5, s5, 1       # i++ (check next row)
    j find_max_pivot

pivot_found:
    # At this point: s7 = max_row (row with largest |A[*][k]|)
    #                ft2 = |A[max_row][k]| (magnitude of best pivot)
    
    # --- STEP 2: ROW SWAP (if needed) ---
    beq s7, s4, no_swap_needed  # If max_row == k, no swap needed

    # Swap entire rows k and max_row
    li s6, 0            # s6 = j = 0 (column index)

swap_loop:
    bge s6, s2, swap_done  # If j >= N, done swapping this row

    # Load A[k][j]
    mul t1, s4, s2       # t1 = k * N
    add t1, t1, s6       # t1 = k*N + j
    slli t1, t1, 2       # t1 = byte offset
    add t1, s1, t1       # t1 = &A[k][j]
    flw fa5, 0(t1)       # fa5 = A[k][j]

    # Load A[max_row][j]
    mul t2, s7, s2       # t2 = max_row * N
    add t2, t2, s6       # t2 = max_row*N + j
    slli t2, t2, 2       # t2 = byte offset
    add t2, s1, t2       # t2 = &A[max_row][j]
    flw ft5, 0(t2)       # ft5 = A[max_row][j]

    # Perform swap
    fsw ft5, 0(t1)       # A[k][j] = ft5 (old A[max_row][j])
    fsw fa5, 0(t2)       # A[max_row][j] = fa5 (old A[k][j])

    addi s6, s6, 1       # j++ (next column)
    j swap_loop

swap_done:
    addi s8, s8, 1      # swap_count++ (each swap negates determinant sign)

no_swap_needed:
    # --- STEP 3: CHECK FOR ZERO PIVOT ---
    # After swapping, load the actual pivot value A[k][k]
    mul t1, s4, s2       # t1 = k * N
    add t1, t1, s4       # t1 = k*N + k
    slli t1, t1, 2       # t1 = byte offset
    add t1, s1, t1       # t1 = &A[k][k]
    flw ft1, 0(t1)       # ft1 = pivot value A[k][k]

    # *** CRITICAL: Check if pivot is zero ***
    # If the pivot is zero, the matrix is singular and det(A) = 0
    # This prevents division by zero (which would produce NaN)
    fabs.s ft3, ft1      # ft3 = |pivot|
    la t0, float_zero
    flw ft4, 0(t0)       # ft4 = 0.0
    feq.s t0, ft3, ft4   # t0 = 1 if |pivot| == 0, else 0
    bnez t0, determinant_is_zero  # If pivot is zero, det = 0

    # --- STEP 4: GAUSSIAN ELIMINATION ---
    # Eliminate all entries below the pivot (make them zero)
    # Skip if this is the last row (no rows below to eliminate)
    addi t0, s2, -1      # t0 = N - 1
    bge s4, t0, skip_elimination  # If k >= N-1, skip elimination

    addi s5, s4, 1       # s5 = i = k+1 (first row to eliminate)

# For each row i below the pivot row k
eliminate_rows:
    bge s5, s2, skip_elimination  # If i >= N, done with elimination

    # Load A[i][k] (the element to eliminate)
    mul t2, s5, s2       # t2 = i * N
    add t2, t2, s4       # t2 = i*N + k
    slli t2, t2, 2       # t2 = byte offset
    add t2, s1, t2       # t2 = &A[i][k]
    flw ft2, 0(t2)       # ft2 = A[i][k]

    # Compute elimination factor: factor = A[i][k] / A[k][k]
    fdiv.s fa4, ft2, ft1 # fa4 = factor (safe because ft1 != 0)

    # Update row i: A[i][j] = A[i][j] - factor * A[k][j]
    # for all columns j from k+1 to N-1
    # (Note: We don't update A[i][k] itself as it becomes 0)
    addi s6, s4, 1       # s6 = j = k+1 (start from column after pivot)

# Update each element in row i (columns k+1 to N-1)
update_row:
    bge s6, s2, row_updated  # If j >= N, done updating this row

    # Load A[k][j] (pivot row element)
    mul a4, s4, s2       # a4 = k * N
    add a4, a4, s6       # a4 = k*N + j
    slli a4, a4, 2       # a4 = byte offset
    add a4, s1, a4       # a4 = &A[k][j]
    flw fa5, 0(a4)       # fa5 = A[k][j]

    # Load A[i][j] (current row element to update)
    mul a5, s5, s2       # a5 = i * N
    add a5, a5, s6       # a5 = i*N + j
    slli a5, a5, 2       # a5 = byte offset
    add a5, s1, a5       # a5 = &A[i][j]
    flw ft5, 0(a5)       # ft5 = A[i][j]

    # Perform update: A[i][j] -= factor * A[k][j]
    fmul.s ft6, fa4, fa5 # ft6 = factor * A[k][j]
    fsub.s ft5, ft5, ft6 # ft5 = A[i][j] - ft6
    fsw ft5, 0(a5)       # Store updated A[i][j]

    addi s6, s6, 1       # j++ (next column)
    j update_row

row_updated:
    addi s5, s5, 1       # i++ (next row to eliminate)
    j eliminate_rows

skip_elimination:
    addi s4, s4, 1       # k++ (move to next pivot row)
    j outer_loop

# --- SPECIAL CASE: Zero Pivot Found ---
# If we found a zero pivot, the matrix is singular and det(A) = 0
determinant_is_zero:
    la t0, float_zero
    flw ft0, 0(t0)       # ft0 = 0.0
    fsw ft0, 0(s3)       # Store 0.0 as determinant
    j det_done           # Skip to cleanup (don't compute diagonal product)

# --- STEP 5: COMPUTE DETERMINANT FROM DIAGONAL ---
# After Gaussian elimination, A is upper triangular
# det(A) = product of diagonal elements * (-1)^swap_count
triangulation_complete:
    # Initialize product to 1.0
    la t0, float_one
    flw ft0, 0(t0)       # ft0 = 1.0 (accumulator for determinant)

    li t1, 0             # t1 = i = 0 (diagonal index)

# Multiply all diagonal elements: det = A[0][0] * A[1][1] * ... * A[N-1][N-1]
multiply_diagonal:
    bge t1, s2, diagonal_done  # If i >= N, done multiplying

    # Load A[i][i] (diagonal element)
    mul t2, t1, s2       # t2 = i * N
    add t2, t2, t1       # t2 = i*N + i (diagonal index)
    slli t2, t2, 2       # t2 = byte offset
    add t2, s1, t2       # t2 = &A[i][i]
    flw ft1, 0(t2)       # ft1 = A[i][i]

    fmul.s ft0, ft0, ft1 # ft0 *= A[i][i] (accumulate product)

    addi t1, t1, 1       # i++ (next diagonal element)
    j multiply_diagonal

diagonal_done:
    # --- STEP 6: APPLY SIGN CORRECTION ---
    # Each row swap negates the determinant
    # If swap_count is odd, negate the result
    andi t0, s8, 1       # t0 = swap_count & 1 (1 if odd, 0 if even)
    beqz t0, positive_sign  # If even number of swaps, keep sign positive

    fneg.s ft0, ft0      # Negate determinant (odd number of swaps)

positive_sign:
    # Store final determinant result
    fsw ft0, 0(s3)       # *det_result = ft0

det_done:
    # === EPILOGUE: Restore registers and return ===
    lw ra, 36(sp)        # Restore return address
    lw s1, 32(sp)        # Restore s1
    lw s2, 28(sp)        # Restore s2
    lw s3, 24(sp)        # Restore s3
    lw s4, 20(sp)        # Restore s4
    lw s5, 16(sp)        # Restore s5
    lw s6, 12(sp)        # Restore s6
    lw s7, 8(sp)         # Restore s7
    lw s8, 4(sp)         # Restore s8
    addi sp, sp, 40      # Deallocate stack frame
    ret                  # Return to caller

#-------------------------------------------------------------------------------
# SUBROUTINE: compare_sum_det
# Computes sum(Y) and compares it to det(A). Stores integer flag
# *flag = 1 if sum(Y) < det(A), else 0.
# Arguments: a0=&Y, a1=N, a2=&det_result, a3=&flag
#-------------------------------------------------------------------------------
compare_sum_det:
    addi sp, sp, -20
    sw ra, 16(sp)
    sw s1, 12(sp)
    sw s2, 8(sp)
    sw s3, 4(sp)
    sw s4, 0(sp)

    mv s1, a0               # s1 = &Y
    mv s2, a1               # s2 = N
    mv s3, a2               # s3 = &det_result
    mv s4, a3               # s4 = &flag (address to store result)

    # sum(Y) loop: reuse ft0 as accumulator
    la t0, float_zero
    flw ft0, 0(t0)          # ft0 = 0.0
    li t1, 0                # t1 = i = 0
csum_loop:
    bge t1, s2, csum_done
    slli t2, t1, 2
    add  a4, s1, t2
    flw  ft1, 0(a4)         # ft1 = Y[i]
    fadd.s ft0, ft0, ft1    # ft0 += Y[i]
    addi t1, t1, 1
    j csum_loop
csum_done:
    # load det (float) into ft2
    flw ft2, 0(s3)

    # flt.s rd, a, b sets rd = 1 if a < b else 0, result is integer register
    flt.s t1, ft0, ft2      # t1 = (sum < det) ? 1 : 0
    sw t1, 0(s4)            # store integer result into *flag

    # restore registers and return
    lw ra, 16(sp)
    lw s1, 12(sp)
    lw s2, 8(sp)
    lw s3, 4(sp)
    lw s4, 0(sp)
    addi sp, sp, 20
    ret

