# 🌐 N-Body Simulation - Phase 3: MPI Distributed Computing
> **Distributed-memory version of the solver, written with MPI.**

![C++](https://img.shields.io/badge/C++-17-blue?style=for-the-badge&logo=c%2B%2B)
![MPI](https://img.shields.io/badge/MPI-Distributed_Memory-success?style=for-the-badge)
![Focus](https://img.shields.io/badge/Focus-Communication_Overhead-purple?style=for-the-badge)

---

> **Correction (Dec 2026):** earlier versions of this README described this run as a "4-node cluster". It was
> `mpirun -np 4` on one laptop: 4 MPI processes on one machine, with no network between them. The text below
> has been corrected.

## 🚀 Architectural Shift: Distributed Memory
Phase 2 shares one array between threads. Here every MPI process (rank) has its own copy of the bodies, as it would
on separate machines, and the ranks exchange positions with messages. The same program can run across several
machines, but so far it has only been run on one.

> **Execution proof for Phase 3 (4 MPI processes on one laptop):**
> <div align="center">
>   <img src="docs/benchmark_p3_1 .png" alt="Benchmark Phase 3" width="60%" />
> </div>

### 🛠 Highlights
* **Domain decomposition:** the $N$ bodies are split evenly between the ranks; with 4 ranks each computes the forces
  on $N/4$ bodies.
* **Synchronization:** after every step `MPI_Allgather` gives every rank the updated positions of all bodies.
* **Overhead:** at $N = 10,000$ the MPI version is slower than OpenMP on the same laptop.

## 📊 Performance (same laptop, N = 10,000, 10 steps)
| Metric | Sequential (1 core) | OpenMP (shared memory) | MPI (4 processes) |
| :--- | :--- | :--- | :--- |
| **Wall time (`real`)** | 2.772 s | **0.620 s** | 1.531 s |
| **Simulation loop** | — | 0.615 s | 1.077 s |

### 🔍 Observation
At $N = 10,000$ MPI is slower than OpenMP even though both use the same laptop. About 0.45 s of the 1.53 s is
starting and stopping the MPI processes (wall time minus loop time). Inside the loop, every step also copies all
positions between processes with `MPI_Allgather`, while OpenMP threads read the same memory directly. MPI pays
off when the work per step grows large enough, or when one machine does not have enough cores or memory; neither
case has been measured here yet.

## 🔨 Compilation & Execution
```bash
# Compile using the MPI C++ wrapper
mpicxx -O3 src/main.cpp -o nbody_mpi

# Run 4 processes on this machine
time mpirun -np 4 ./nbody_mpi
```
