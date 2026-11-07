# Phase 2 — Parallelism Reflection

### Headline Numbers
- **Naive attention:** 259.5 ms
- **Vectorized attention:** 1.07 ms
- **SIMD speedup:** 242.52x
- **CPU training (100 steps):** 456561.0 ms
- **GPU training (100 steps):** 12514.0 ms (36.5x speedup)

### Threading Sweep
- **1 thread:** 2626.348 ms
- **2 threads:** 2124.304 ms
- **4 threads:** 2417.745 ms
- **8 threads:** 2770.359 ms

### Analysis
**1. Why vectorizing won:** 
NumPy dispatches the vectorized operations to an optimized BLAS library (using AVX/SIMD instructions). This allows the CPU to process multiple floating-point operations in a single clock cycle, completely bypassing the massive overhead of sequential Python `for` loops.

**2. Where the thread curve flattened and why:** 
The performance peaked at 2 threads (2124.3 ms) and started degrading at 4 and 8 threads. This happens because the Colab CPU instance has a very limited number of physical cores. Beyond 2 threads, the overhead of context switching and thread coordination costs more time than the actual computation saves.

**3. What made the GPU faster and what would not benefit:** 
The GPU is massively parallel (thousands of CUDA cores), which is perfect for the dense matrix multiplications dominating Transformer models. However, operations with heavy sequential dependencies, complex branching, or I/O bound tasks (like data loading element by element) would not benefit and could even be bottlenecked by CPU-to-GPU memory transfer times.

**4. Where does parallelism stop helping, and why?** 
In our CPU experiment, parallelism stopped helping beyond 2 threads (time increased from 2124 ms to 2417 ms). Parallelism becomes detrimental when the "contention point" is reached: the synchronization and communication overhead between parallel workers exceeds the computational time saved by dividing the workload.
