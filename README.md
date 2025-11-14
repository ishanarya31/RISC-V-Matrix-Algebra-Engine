# RISC-V Matrix Algebra Engine

A pure RISC-V assembly implementation of fundamental matrix operations, featuring matrix-vector multiplication and determinant computation using Gaussian elimination with partial pivoting.

## 🎯 Project Overview

This project demonstrates low-level numerical computing by implementing core linear algebra operations entirely in RISC-V assembly (RV32IMF ISA). It showcases:

- **Matrix-vector multiplication** (Y = A×X)
- **Determinant computation** via Gaussian elimination with partial pivoting
- **Floating-point operations** using RISC-V's F extension
- **Robust numerical methods** with zero-pivot detection

## 🚀 Features

### Core Operations
- ✅ Matrix-vector multiplication for N×N matrices
- ✅ Determinant calculation with O(N³) complexity
- ✅ Partial pivoting for numerical stability
- ✅ Zero-pivot detection (prevents NaN from singular matrices)
- ✅ Automatic sign correction for row swaps

### Implementation Highlights
- Pure assembly code (no C runtime dependencies)
- Efficient row-major matrix storage
- IEEE 754 floating-point arithmetic
- Comprehensive inline documentation
- Memory-safe stack frame management

## 📋 Requirements

- **ISA**: RISC-V RV32IMF (32-bit with Integer, Multiply/Divide, and Float extensions)
- **Simulator**: RARS, RIPES, or compatible RISC-V simulator
- **Memory**: ~200 bytes for 6×6 matrices + stack space

## 🔧 Building and Running

### Using RARS (Recommended)
```bash
# Download RARS from https://github.com/TheThirdOne/rars
java -jar rars.jar matrix_algebra.s
```

### Using RIPES
```bash
# Load the .s file in RIPES GUI
# Set processor to RV32IMF
# Run with single-step or continuous execution
```

## 📊 Example Output

```
Matrix–Vector Result Y: [91.0, 217.0, 343.0, 469.0, 595.0, 721.0]
Determinant Computation: 0.0
Comparison: Sum(Y) = 2436.0 -> Sum(Y) > det(A) -> comparison_flag = 0
```

## 🏗️ Project Structure

```
matrix_algebra.s
├── Data Section
│   ├── Matrix A (6×6, row-major)
│   ├── Vector X (6 elements)
│   ├── Vector Y (output buffer)
│   └── Constants & strings
│
└── Text Section
    ├── main              # Program entry point
    ├── matvec_mul        # Matrix-vector multiplication
    ├── det_approx        # Determinant via Gaussian elimination
    ├── compare_sum_det   # Comparison logic
    └── sum_vector        # Vector summation utility
```

## 🧮 Algorithm Details

### Matrix-Vector Multiplication
Computes Y = A×X using nested loops:
```
for i in 0..N-1:
    Y[i] = Σ(A[i][j] × X[j]) for j in 0..N-1
```
**Complexity**: O(N²)

### Determinant Computation
Uses Gaussian elimination with partial pivoting:
1. **Partial Pivoting**: Find row with largest absolute value in pivot column
2. **Row Swap**: Exchange rows to place best pivot on diagonal
3. **Elimination**: Zero out entries below pivot
4. **Diagonal Product**: Multiply diagonal elements
5. **Sign Correction**: Apply (-1)^(number of swaps)

**Complexity**: O(N³)

**Special Cases**:
- Zero pivot → det(A) = 0 (singular matrix)
- Prevents division by zero (avoids NaN)

## 🎓 Educational Value

This project is ideal for learning:
- **Computer Architecture**: Understanding RISC-V ISA at machine level
- **Numerical Methods**: Gaussian elimination, pivoting strategies
- **Assembly Programming**: Register allocation, calling conventions, stack management
- **Floating-Point**: IEEE 754 operations in hardware

## 🐛 Known Limitations

- Fixed matrix size (6×6) - can be modified by changing `N` constant
- In-place Gaussian elimination (matrix A is overwritten)
- No overflow/underflow detection
- Assumes IEEE 754 compliance for floating-point

## 🔮 Future Enhancements

- [ ] Dynamic matrix sizing
- [ ] LU decomposition with explicit L and U matrices
- [ ] Matrix inversion
- [ ] Eigenvalue computation
- [ ] SIMD optimizations (RVV extension)
- [ ] Sparse matrix support

## 📚 References

- [RISC-V Specification](https://riscv.org/technical/specifications/)
- [Gaussian Elimination Algorithm](https://en.wikipedia.org/wiki/Gaussian_elimination)
- [Numerical Recipes (3rd Edition)](http://numerical.recipes/)

## 📝 License

This project is open source and available under the MIT License.

## 👤 Author

Created as a demonstration of low-level numerical computing in RISC-V assembly.

## 🤝 Contributing

Contributions, issues, and feature requests are welcome! Feel free to check the issues page.

---

**Note**: This is an educational project demonstrating assembly-level matrix operations. For production use, consider optimized libraries like BLAS/LAPACK.
