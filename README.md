# 🌌 High-Performance N-Body Simulation Engine

<div align="center">

![C++](https://img.shields.io/badge/C++-17-00599C?style=for-the-badge&logo=c%2B%2B&logoColor=white)
![OpenMP](https://img.shields.io/badge/Compute-OpenMP-FF9900?style=for-the-badge)
![MPI](https://img.shields.io/badge/Distributed-MPI-008000?style=for-the-badge)
![CUDA](https://img.shields.io/badge/GPU-CUDA-76B900?style=for-the-badge&logo=nvidia&logoColor=white) <br>
![CMake](https://img.shields.io/badge/Build-CMake-064F8C?style=for-the-badge&logo=cmake&logoColor=white)
![Linux](https://img.shields.io/badge/OS-Ubuntu-E95420?style=for-the-badge&logo=ubuntu&logoColor=white)

</div>

## ⚠️ Correction (December 2026): my earlier numbers were wrong

I measured several results in this repository incorrectly and reported them as fact. They are withdrawn:

| Earlier claim | What actually happened |
| :--- | :--- |
| CUDA: **1,000,000 bodies in 0.055 s** | No GPU kernel ran. The program printed `Total GPU time: 0 seconds`; 0.055 s was only the program starting and exiting. The old code checked no CUDA error, and its force formula overflowed `float`. Details in [Phase 4](./phase4_cuda). |
| MPI ran on a **4-node cluster** | It was `mpirun -np 4` on one laptop: 4 processes on one machine, no network. |
| Sequential: **~5.0 s**, OpenMP **8.06×** faster | The sequential screenshot shows 2.772 s, so OpenMP (0.620 s) was **4.5×** faster on that laptop. |
| Phase 1 uses Newton's third law to halve the work | The code computes every pair; the claim was removed. |

The CPU versions were re-measured in December 2026 (below, with screenshots). The CUDA code was rewritten to check
every error and verify its result; no GPU time is reported until it has been measured with it.

---

## 📖 Summary

This project simulates the gravitational interaction of $N$ bodies in 3D by direct summation, $O(N^2)$: one step
computes $N(N-1)$ pair interactions. The same solver is written four times, from a sequential baseline to OpenMP,
MPI and CUDA, to study how each kind of parallelism behaves.

---

## 🏗️ The 4 Phases

### 📍 [Phase 1: Sequential Baseline](./phase1_sequential)
* C++17, Newton's law of gravitation, Euler integration, `SOFTENING` constant against division by zero.

### ⚡ [Phase 2: Shared-Memory Parallelization](./phase2_openmp)
* OpenMP `parallel for` with dynamic scheduling. Each thread writes only its own bodies' velocities, so there is no
  data race and no lock or atomic.
* About **4× faster on 4 cores** at $N = 100,000$; runs $N = 1,000,000$ ($10^{12}$ interactions per step).

### 🌐 [Phase 3: Distributed-Memory Compute](./phase3_mpi)
* MPI: the bodies are split between ranks, and `MPI_Allgather` shares positions after every step.
* Tested as 4 processes on one laptop. At $N = 10,000$ it is slower than OpenMP because of process startup and
  copying positions between processes every step.

### 🚀 [Phase 4: CUDA](./phase4_cuda)
* One GPU thread per body, `rsqrtf`. The rewritten version checks every CUDA call, splits the work into launches
  that the Windows/WSL watchdog allows, and compares its result with a double-precision CPU sum (`PASS`/`FAIL`).
* **GPU result: not yet measured.**

---

## 📈 Benchmarks

### Re-measured, December 2026 (Intel Xeon @ 2.30 GHz, 4 cores, g++ 13.3 `-O3`)

| Version | N | Steps | Threads | Time (`real`) | Speedup |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Phase 1 (Sequential) | 10,000 | 10 | 1 | 2.841 s | — |
| Phase 2 (OpenMP) | 10,000 | 10 | 4 | 0.705 s | 4.0× vs sequential |
| Phase 1 (Sequential) | 100,000 | 1 | 1 | 35.288 s | — |
| Phase 2 (OpenMP) | 100,000 | 1 | 1 | 35.510 s | 1.00× |
| Phase 2 (OpenMP) | 100,000 | 1 | 4 | 8.875 s | **4.00×** vs 1 thread |
| Phase 2 (OpenMP) | 1,000,000 | 1 | 4 | 859.396 s (14 min 19 s) | — |

Ten times more bodies took 97× longer, as $O(N^2)$ predicts. Over 5 repeated runs at $N = 100,000$ the
4-thread median was 8.38 s against 34.05 s on 1 thread (about 4×). Screenshots are in each phase's README.

### First runs on a laptop (N = 10,000, 10 steps)

| Version | Run as | Time (`real`) |
| :--- | :--- | :--- |
| Phase 1 (Sequential) | 1 core | 2.772 s |
| Phase 2 (OpenMP) | all cores | 0.620 s |
| Phase 3 (MPI) | `mpirun -np 4`, same laptop | 1.531 s |
| Phase 4 (CUDA) | — | ~~0.055 s~~ withdrawn, see the correction above |

---

## ⚙️ Build

Each phase builds on its own (there is no top-level `CMakeLists.txt`).

### Prerequisites
* **Compiler:** GCC 9.0+ or Clang 10.0+
* **Libraries/Drivers:** OpenMP, OpenMPI, NVIDIA CUDA Toolkit (Phase 4)

### Project Structure
```text
n-body-simulation-hpc/
├── phase1_sequential/      # Baseline single-threaded implementation
├── phase2_openmp/          # Multi-threaded OpenMP version
├── phase3_mpi/             # Distributed-memory MPI version
├── phase4_cuda/            # CUDA version (error-checked, self-verifying)
└── README.md
```

### Quick Start
```bash
git clone https://github.com/HoangDuc1003/n-body-simulation-hpc.git
cd n-body-simulation-hpc

# Phase 1 and 2: N bodies and steps come from the command line (defaults: 10000 10)
g++ -O3 phase1_sequential/src/main.cpp -o nbody_seq
g++ -O3 -fopenmp phase2_openmp/src/main.cpp -o nbody_omp
time ./nbody_seq 10000 10
time OMP_NUM_THREADS=4 ./nbody_omp 100000 1

# Phase 3
mpicxx -O3 phase3_mpi/src/main.cpp -o nbody_mpi && time mpirun -np 4 ./nbody_mpi

# Phase 4 (needs an NVIDIA GPU; report the time only if it prints PASS)
nvcc -O3 -use_fast_math -arch=native phase4_cuda/src/main.cu -o nbody_cuda && ./nbody_cuda 1000000 3
```

## 📧 Contact

- **Developer**: Hoang Duc
- **Specialization**: Backend Architecture, Systems Engineering, & High-Performance Computing
- **Email**: hhprolay@gmail.com
- **Project Link**: https://github.com/HoangDuc1003/n-body-simulation-hpc
