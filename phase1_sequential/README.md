# 🌌 N-Body Simulation - Phase 1: Sequential Baseline
> **The foundational physics engine for gravitational interaction.**

![C++](https://img.shields.io/badge/C++-17-blue?style=for-the-badge&logo=c%2B%2B)
![Status](https://img.shields.io/badge/Status-Completed-success?style=for-the-badge)

---

## 📖 Overview
This sub-project implements the core logic for simulating gravitational interactions between $N$ bodies in a 3D
environment. It is the **baseline** that the parallel versions are checked and timed against.

## 🛠 Technical Details
* **Algorithm:** direct summation of Newton's law of gravitation, $O(N^2)$: every body sums the pull of all
  $N - 1$ others, so one step computes $N(N-1)$ pair interactions.
* **Integration:** velocities are updated from the forces, then positions from the new velocities (Euler).
* **Accuracy:** a `SOFTENING` constant keeps close encounters from dividing by zero.

> **Correction (Dec 2026):** an earlier version of this README said the code used Newton's third law to halve the
> work and that 10,000 bodies took about 5.0 s. Both were wrong: the loop computes every pair, and the screenshot
> of that run shows 2.772 s.

## 📊 Benchmark
| Machine | N | Steps | Time |
| :--- | :--- | :--- | :--- |
| Laptop (first run) | 10,000 | 10 | 2.772 s |
| 4-core Xeon VM, Dec 2026 | 10,000 | 10 | 2.841 s |
| 4-core Xeon VM, Dec 2026 | 100,000 | 1 | 35.288 s |

> **Benchmark proof:**
> <div align="center">
>   <img src="docs/benchmark_p1_vm.png" alt="Phase 1 benchmark on a 4-core Xeon VM, Dec 2026" />
>   <br><sub>Re-run, December 2026</sub><br><br>
>   <img src="docs/benchmark_p1_1.png" alt="Phase 1 benchmark, first run on a laptop" />
>   <br><sub>First run, laptop</sub>
> </div>

## 🚀 How to Build & Run
```bash
# From this directory
mkdir -p build && cd build
g++ -O3 ../src/main.cpp -o nbody_seq
time ./nbody_seq 10000 10      # N bodies, steps (defaults: 10000, 10)
```
