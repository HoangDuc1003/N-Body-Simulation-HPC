# ⚡ N-Body Simulation - Phase 2: OpenMP Parallelization
> **Achieving massive speedup through Multi-Core Parallel Computing.**

![C++](https://img.shields.io/badge/C++-17-blue?style=for-the-badge&logo=c%2B%2B)
![OpenMP](https://img.shields.io/badge/OpenMP-Enabled-orange?style=for-the-badge)
![Speed](https://img.shields.io/badge/Performance-4.1x_Faster-red?style=for-the-badge)

---

## 🚀 Performance Breakthrough
This version optimizes the simulation by leveraging **OpenMP** to distribute the heavy computational workload across all available CPU cores. 
> **Performance Breakthrough Proof for Phase 2:**
> <div align="center">
>   <img src="docs/benchmark_p2_1.png" alt="Benchmark Phase 2 - 2" width="48%" />
> </div>
### 🛠 Optimization Highlights
* **Parallelization:** Utilizes `#pragma omp parallel for` with `dynamic` scheduling for optimal load balancing.
* **Race Condition Avoidance:** Each thread writes only the velocities of its own bodies and reads positions that do not change during the force loop, so no locks or atomics are needed.
* **Same result as Phase 1:** The velocity checksum is bit-identical to the sequential run for 1, 2, 4, 6 and 12 threads.
* **Compiler-Level Tuning:** Leverages `-O3` and `-fopenmp` flags for maximum throughput.

## 📊 Performance Comparison
| Machine ($N = 10^4$, 10 steps) | Sequential (Phase 1) | OpenMP (Phase 2) | Speedup |
| :--- | :--- | :--- | :--- |
| WSL2 Ubuntu, all threads (screenshots in `docs/`) | 2.772 s | **0.620 s** | **4.47x** |
| i5-11400H, 12 threads, median of 5 runs ([screenshot](../docs/benchmarks/openmp_n1e4.png)) | 3.217 s | **0.783 s** | **4.11x** |

Strong scaling at $N = 10^5$ is in the [main README](../README.md).

## 🔨 Compilation for Maximum Speed
To get the best performance out of your hardware, use this command:
```bash
g++ -O3 -fopenmp src/main.cpp -o nbody_omp
OMP_NUM_THREADS=8 ./nbody_omp 10000 10   # [NUM_BODIES] [NUM_STEPS]
