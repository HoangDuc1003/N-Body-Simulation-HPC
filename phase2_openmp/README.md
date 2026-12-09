# ⚡ N-Body Simulation - Phase 2: OpenMP Parallelization
> **Shared-memory parallel version of the Phase 1 solver.**

![C++](https://img.shields.io/badge/C++-17-blue?style=for-the-badge&logo=c%2B%2B)
![OpenMP](https://img.shields.io/badge/OpenMP-Enabled-orange?style=for-the-badge)
![Speed](https://img.shields.io/badge/4_cores-~4x_faster-red?style=for-the-badge)

---

## 🛠 How it is parallelized
* `#pragma omp parallel for schedule(dynamic)` over the bodies: each iteration sums the force on one body $i$.
* Each thread writes only the velocities of its own bodies and only reads positions, so there is no data race and
  no lock, atomic or critical section.
* Compiled with `-O3 -fopenmp`.

> **Correction (Dec 2026):** an earlier version of this README compared 0.62 s with a sequential time of "~5.0 s"
> and claimed 8.06×. The sequential run actually took 2.772 s (see Phase 1), so the speedup on that laptop was
> **4.5×**.

## 📊 Benchmark (4-core Xeon VM, December 2026)
Strong scaling: same problem, more threads.

| N | Steps | Threads | Time per step | Speedup |
| :--- | :--- | :--- | :--- | :--- |
| 100,000 | 1 | 1 | 35.51 s | 1.00× |
| 100,000 | 1 | 4 | 8.88 s | **4.00×** |
| 1,000,000 | 1 | 4 | 859.40 s | — |

Over 5 repeated runs the 4-thread median was 8.38 s against 34.05 s on 1 thread (about 4×); single runs ranged
from 3.7× to 4.2× because the VM is shared. At $N = 10^6$ one step computes about $10^{12}$ interactions.

> **Benchmark proof:**
> <div align="center">
>   <img src="docs/benchmark_p2_vm.png" alt="OpenMP on a 4-core Xeon VM" />
>   <br><sub>CPU, N = 10,000 with 4 threads, and N = 100,000 with 1 vs 4 threads</sub><br><br>
>   <img src="docs/benchmark_p2_1m.png" alt="OpenMP at N = 1,000,000" />
>   <br><sub>N = 1,000,000</sub><br><br>
>   <img src="docs/benchmark_p2_1.png" alt="OpenMP first run on a laptop" width="60%" />
>   <br><sub>First run, laptop: N = 10,000, 10 steps, 0.620 s (2.772 s sequential)</sub>
> </div>

## 🔨 Build & Run
```bash
mkdir -p build && cd build
g++ -O3 -fopenmp ../src/main.cpp -o nbody_omp
OMP_NUM_THREADS=4 ./nbody_omp 100000 1     # N bodies, steps (defaults: 10000, 10)
```
