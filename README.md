# 🌌 High-Performance N-Body Simulation Engine

<div align="center">

![C++](https://img.shields.io/badge/C++-17%2F20-00599C?style=for-the-badge&logo=c%2B%2B&logoColor=white)
![OpenMP](https://img.shields.io/badge/Compute-OpenMP-FF9900?style=for-the-badge)
![MPI](https://img.shields.io/badge/Network-MPI-008000?style=for-the-badge)
![CUDA](https://img.shields.io/badge/Hardware-CUDA_GPU-76B900?style=for-the-badge&logo=nvidia&logoColor=white) <br>
![CMake](https://img.shields.io/badge/Build-CMake-064F8C?style=for-the-badge&logo=cmake&logoColor=white)
![Linux](https://img.shields.io/badge/OS-Ubuntu-E95420?style=for-the-badge&logo=ubuntu&logoColor=white)

</div>

## 📖 Executive Summary

This project simulates the gravitational interactions of $N$ bodies in 3D space with direct summation, which costs $O(N^2)$ per step.

The same solver is written four times, each phase in its own folder: a sequential baseline, a shared-memory OpenMP version, a distributed-memory MPI version and a CUDA version. Phases 1 to 3 compute bit-identical results (see [Correctness](#-correctness)), so their timings can be compared directly.

---

## 🏗️ Architectural Evolution (The 4 Phases)

### 📍 [Phase 1: Sequential Baseline](./phase1_sequential)
* **Focus:** Algorithmic correctness and mathematical foundation.
* **Core Tech:** C++17, Newton's Law of Universal Gravitation, semi-implicit Euler integration.
* **Details:** A `SOFTENING` term keeps the force finite when two bodies get very close. Every pair is computed in both directions (no Newton's-3rd-law halving), so the loop order is the same as in the parallel phases.

### ⚡ [Phase 2: Shared-Memory Parallelization](./phase2_openmp)
* **Focus:** Multi-core CPU utilization.
* **Core Tech:** OpenMP `parallel for` with `schedule(dynamic)`.
* **Details:** Each thread owns a set of bodies and writes only their velocities, while positions are read-only during the force loop. That removes data races without locks or atomics.

### 🌐 [Phase 3: Distributed-Memory Compute](./phase3_mpi)
* **Focus:** Domain decomposition and communication cost.
* **Core Tech:** MPI.
* **Details:** Each rank owns a contiguous block of bodies; when $N$ is not divisible by the number of ranks, the first ranks take one extra body. After every step the blocks are exchanged with `MPI_Allgatherv`, so each rank holds all positions for the next step.

### 🚀 [Phase 4: Hardware Acceleration](./phase4_cuda)
* **Focus:** SIMT execution, one CUDA thread per body.
* **Core Tech:** NVIDIA CUDA C++.
* **Status: not benchmarked yet.** The earlier run reported `Total GPU time: 0 seconds` ([screenshot](./phase4_cuda/docs/benchmark_p4_1.png)), which means the kernels never ran, so its 0.055 s was not a real result. The kernel also overflowed `float` (`G * m_i * m_j` reaches ~1e49 with masses up to 1e30). Both are fixed: the kernel now accumulates accelerations (`G * m_j / r^3`) and the program checks for CUDA errors. A new timing is still needed on a machine with the CUDA Toolkit.

---

## 📈 Performance Metrics

All numbers below are the **median of 5 runs**, measured with [`bench/bench.sh`](./bench/bench.sh) on an Intel Core i5-11400H laptop (6 cores / 12 threads, Windows 11, GCC 16.1 from MSYS2, MS-MPI 10.1, **on battery**, with other apps open). The screenshots in [`docs/benchmarks`](./docs/benchmarks) show every run.

### $N = 10^4$, 10 steps ([screenshot](./docs/benchmarks/openmp_n1e4.png), [MPI screenshot](./docs/benchmarks/mpi_n1e4.png))

| Version | Workers | Time | Speedup vs sequential |
| :--- | :--- | :--- | :--- |
| Phase 1 sequential | 1 | 3.217 s | 1.00x |
| Phase 2 OpenMP | 1 thread | 3.514 s | 0.92x |
| Phase 2 OpenMP | 4 threads | 1.255 s | 2.56x |
| Phase 2 OpenMP | 12 threads | 0.783 s | 4.11x |
| Phase 3 MPI (one machine) | 1 process | 3.430 s | 0.94x |
| Phase 3 MPI (one machine) | 4 processes | 1.520 s | 2.12x |
| Phase 3 MPI (one machine) | 6 processes | 1.198 s | 2.69x |

### OpenMP strong scaling, $N = 10^5$, 1 step ([screenshot](./docs/benchmarks/openmp_n1e5.png))

@LARGE_TABLE@

*Notes:* On one machine MPI is slower than OpenMP with the same number of workers, because every rank copies all bodies with `MPI_Allgatherv` after every step, while OpenMP threads share memory. The MPI runs above use processes on one laptop, not a multi-node cluster.

---

## ✅ Correctness

Every program prints `Checksum (sum |v|)`, the sum of the absolute velocity components after the last step. Velocities depend only on the computed forces, and each body sums its forces in the same order in every version, so the checksum must be **bit-identical** for any thread or process count:

| Run ($N = 10^4$, 10 steps) | Checksum |
| :--- | :--- |
| Phase 1 sequential, Phase 2 with 1/2/4/6/12 threads | `0.0024512652968685092` |
| Phase 3 with 1/2/4/6 processes | `245166501.62281182` |

(Phase 3 uses a different initial state, larger masses and distances, so its checksum differs from phases 1–2.)

---

## ⚙️ Build & Run

### Prerequisites
* **Compiler:** GCC 9.0+ or Clang 10.0+
* **Build System:** CMake 3.10+ (3.18+ for CUDA)
* **Libraries/Drivers:** OpenMP, an MPI implementation (OpenMPI, MPICH or MS-MPI), NVIDIA CUDA Toolkit for phase 4

### 📂 Project Structure
```text
N-Body-Simulation-HPC/
├── phase1_sequential/      # Baseline single-threaded implementation
├── phase2_openmp/          # Multi-threaded OpenMP version
├── phase3_mpi/             # Distributed-memory MPI version
├── phase4_cuda/            # CUDA kernel, one thread per body
├── bench/bench.sh          # Benchmark: median of 5 runs + checksum check
├── docs/benchmarks/        # Benchmark screenshots
└── README.md
```

### Quick Start
Each phase is its own CMake project:
```bash
git clone https://github.com/HoangDuc1003/N-Body-Simulation-HPC.git
cd N-Body-Simulation-HPC

for p in phase1_sequential phase2_openmp phase3_mpi; do
    cmake -S $p -B $p/build -DCMAKE_BUILD_TYPE=Release && cmake --build $p/build
done

# Every program takes optional arguments: [NUM_BODIES] [NUM_STEPS] (default 10000 10)
./phase1_sequential/build/nbody_sim 10000 10
OMP_NUM_THREADS=8 ./phase2_openmp/build/nbody_sim_2 10000 10
mpirun -np 4 ./phase3_mpi/build/nbody_mpi 10000 10

# Reproduce the tables above
bash bench/bench.sh small   # phase 1 vs phase 2, N = 10^4
bash bench/bench.sh large   # OpenMP strong scaling, N = 10^5
bash bench/bench.sh mpi     # phase 3, N = 10^4
```

## 📧 Contact

- **Developer**: Hoang Duc
- **Specialization**: Backend Architecture, Systems Engineering, & High-Performance Computing
- **Email**: hhprolay@gmail.com
- **Project Link**: https://github.com/HoangDuc1003/N-Body-Simulation-HPC
