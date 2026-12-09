# 🌌 N-Body Simulation - Phase 1: Sequential Baseline
> **The foundational physics engine for gravitational interaction.**

![C++](https://img.shields.io/badge/C++-17-blue?style=for-the-badge&logo=c%2B%2B)
![Status](https://img.shields.io/badge/Status-Completed-success?style=for-the-badge)

---

## 📖 Overview
This sub-project implements the core logic for simulating gravitational interactions between $N$ bodies in a 3D environment. It serves as the **Baseline** to verify mathematical accuracy before applying high-performance optimizations.

## 🛠 Technical Details
* **Algorithm:** Implements Newton's Law of Universal Gravitation with $O(N^2)$ time complexity.
* **Loop order:** Every pair is computed in both directions (no Newton's-3rd-law halving), so the summation order matches phases 2 and 3 and the results are bit-identical.
* **Accuracy:** Features a `SOFTENING` constant to handle close-range interactions and prevent singularities.

## 📊 Benchmark
* **Dataset:** 10,000 bodies, 10 steps.
* **Execution Time:** 2.772 s (WSL2 Ubuntu, screenshot below); 3.217 s median of 5 runs on an i5-11400H laptop on battery ([screenshot](../docs/benchmarks/openmp_n1e4.png)).
* **Performance:** Limited to a single CPU core execution.

> **Benchmark Proof for Phase 1:**
> <div align="center">
>   <img src="docs/benchmark_p1_1.png" alt="Benchmark Phase 1" />
> </div>

## 🚀 How to Build & Run
```bash
# From this directory
mkdir build && cd build
cmake -DCMAKE_BUILD_TYPE=Release ..
make
./nbody_sim              # default: 10000 bodies, 10 steps
./nbody_sim 20000 5      # [NUM_BODIES] [NUM_STEPS]
