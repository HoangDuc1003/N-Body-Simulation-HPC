# 🌐 N-Body Simulation - Phase 3: MPI Distributed Computing
> **Scaling beyond a single machine through distributed memory architecture.**

![C++](https://img.shields.io/badge/C++-17-blue?style=for-the-badge&logo=c%2B%2B)
![MPI](https://img.shields.io/badge/MPI-Distributed_Network-success?style=for-the-badge)
![Network](https://img.shields.io/badge/Focus-Network_Latency-purple?style=for-the-badge)

---

## 🚀 Architectural Shift: Distributed Memory
While Phase 2 shares one memory between threads, this phase gives every MPI process its own memory, so the same code can run across several machines. The bodies are partitioned between the processes, and the processes exchange positions with the Message Passing Interface (**MPI**) after every step. The measurements below use several processes on **one machine**, not a multi-node cluster.

> **Execution Proof for Phase 3 (4 processes on one laptop, WSL2):**
> <div align="center">
>   <img src="docs/benchmark_p3_1 .png" alt="Benchmark Phase 3" width="60%" />
> </div>

### 🛠 System Engineering Highlights
* **Domain Decomposition:** Each process owns a contiguous block of about $N/P$ bodies. When $N$ is not divisible by $P$, the first $N mod P$ processes take one extra body, so no body is left out.
* **Synchronization:** `MPI_Allgatherv` exchanges the updated blocks at the end of every step, so every process holds all positions for the next step.
* **Same result for any $P$:** The velocity checksum is bit-identical for 1, 2, 3, 4 and 6 processes.

## 📊 Performance & Latency Analysis
| Machine ($N = 10^4$, 10 steps) | Sequential | OpenMP | MPI, 4 processes |
| :--- | :--- | :--- | :--- |
| WSL2 Ubuntu (screenshots in `docs/`) | 2.772 s | **0.620 s** | 1.077 s (1.531 s incl. `mpirun` start-up) |
| i5-11400H, median of 5 runs ([screenshot](../docs/benchmarks/mpi_n1e4.png)) | 3.217 s | **1.255 s** (4 threads) | 1.520 s |

### 🔍 Engineering Observation (The Amdahl's Law Effect)
For $N = 10,000$ on one machine, **Phase 3 (MPI) is slower than Phase 2 (OpenMP)** with the same number of workers. OpenMP threads read the shared positions directly, while every MPI process must copy all $N$ bodies with `MPI_Allgatherv` after every step, and `mpirun` adds start-up time. The MPI version pays off when the bodies no longer fit on one machine, or when more cores are needed than one machine has.

## 🔨 Cluster Compilation & Execution
To build and run this simulation across multiple processes (simulating cluster nodes), use the MPI wrappers:

```bash
# Compile using MPI C++ Wrapper
mpicxx -O3 src/main.cpp -o nbody_mpi

# Run 4 processes: [NUM_BODIES] [NUM_STEPS]
mpirun -np 4 ./nbody_mpi 10000 10
