# N-Body Simulation HPC

One 3D gravitational solver, four execution models. The benchmark measures how long
each implementation takes to advance **the same FP64 state** by a fixed number of
steps. The primary GPU speedup includes host-to-device and device-to-host copies.

## FP64 benchmark on a GeForce GTX 1650

For **10,000 bodies and 10 steps**, CUDA was **4.12× faster than Sequential**,
**1.76× faster than OpenMP** and **1.57× faster than MPI** on this machine.
Each trial evaluated 999,900,000 directed interactions after one warm-up step
and an input reset. The table uses five trials per phase with seed 42.

| Phase | Median (ms) | IQR (ms) | Million interactions/s | Speedup vs. Sequential |
| --- | ---: | ---: | ---: | ---: |
| Sequential | 3,485.012 | 201.862 | 286.91 | 1.00× |
| OpenMP, 4 threads | 1,487.016 | 186.650 | 672.42 | 2.34× |
| MPI, 4 local ranks | 1,325.624 | 98.930 | 754.29 | 2.63× |
| CUDA, including both transfers | **845.199** | **1.847** | **1,183.04** | **4.12×** |

The CUDA kernel sequence alone took 844.382 ms at the median. All speedups
use wall time. Every final mass, position and velocity component matched the
Sequential reference exactly across all 20 trials (`max_error_ratio = 0`).
The analytic two-body check and all six Python tests passed.

[Raw timings and validation results](docs/benchmarks/fp64-10000-10-20261212-231403.json) ·
[Source at `5e01402`](https://github.com/HoangDuc1003/N-Body-Simulation-HPC/tree/5e01402fa8089052bc9066e48d2ad7aa23ab71fa) ·
12 December 2026

<details>
<summary>Hardware and build settings</summary>

- Intel Core i5-11400H (6 cores, 12 logical processors), 16 GiB RAM, NVIDIA GeForce GTX 1650 (4 GiB, SM 7.5), driver 610.62.
- Windows 11 build 26200, AC power, Balanced power plan, default process affinity. Python 3.11.9 reports the Windows kernel version as `Windows-10-10.0.26200-SP0` in the JSON.
- CMake 3.31.10, Ninja 1.13.0, x64 Release, MSVC 19.44.35230 (`/O2 /fp:precise`), MS-MPI 10.1.12498.52, CUDA 12.9.86 (`-arch=native --fmad=false`).
- The run used the [Windows command below](#windows-quick-start). CMake's GPU detection probe also used Release (`-DCMAKE_TRY_COMPILE_CONFIGURATION=Release`).

</details>

Archived screenshots predate the shared FP64 workload. The old CUDA timing
was invalid and has been excluded from this comparison.

## What changes between phases?

| Phase | Parallel work | Timed region |
| --- | --- | --- |
| [Sequential](phase1_sequential/) | Single CPU thread | All simulation steps |
| [OpenMP](phase2_openmp/) | Static partition across CPU threads | Team creation, steps and barriers |
| [MPI](phase3_mpi/) | Contiguous partitions across ranks, replicated state | Slowest rank, including every Allgatherv |
| [CUDA](phase4_cuda/) | One thread per target, 256 threads per block | Input copy, both kernels per step, synchronization and output copy |

All phases call [the same C++ functions](common/nbody.hpp) for initialization,
acceleration and position updates. The direct solver evaluates every directed
pair except self-interactions, in ascending source index order. Each step updates
all velocities before moving any bodies (symplectic Euler).

- FP64 throughout, including masses, force accumulation and integration. No fast math.
- Seed 42, MT19937. Each position component is (u − 2³¹)/2 and mass is (u + 1) × 2⁶⁷,
  using four successive unsigned 32-bit draws per body. Initial velocity is zero.
- G = 6.67430 × 10⁻¹¹, time step = 0.01, squared-distance softening = 10⁻⁹.
- O(N²) work per step and O(N) state per process. MPI exchanges O(N) state per rank per step.

## Windows quick start

Use **x64 Developer PowerShell for Visual Studio 2022** with Desktop development
with C++, Python 3.9+ and the py launcher, CMake 3.24+, a compatible NVIDIA GPU,
driver and CUDA Toolkit with Visual Studio integration, and the MS-MPI SDK and runtime.
Run from the repository root. Use fresh build directories when switching toolchains.

```powershell
.\bench\run_all.ps1 -N 10000 -Steps 10 -Warmup 1 -Runs 5 -Threads 4 -Ranks 4
```

The script builds Release binaries, runs an analytic two-body test, checks small
workloads across all selected binaries, then writes a timestamped JSON report to
`phase1_sequential/build/`. Use this shorter command when MS-MPI is unavailable.

```powershell
.\bench\run_all.ps1 -SkipMPI
```

For a CPU-only smoke test use `-SkipMPI -SkipCUDA -N 257 -Steps 4 -Runs 3`.
Only selected binaries are tested. A failed build, test or comparison stops the script.

## Linux quick start

Install CMake 3.24+, a C++17 compiler with OpenMP, MPI development headers and
launcher, Python 3.9+ and the CUDA Toolkit. Use a GPU visible during configuration.

```bash
set -e
for p in phase1_sequential phase2_openmp phase3_mpi; do
  cmake -S "$p" -B "$p/build" -DCMAKE_BUILD_TYPE=Release
  cmake --build "$p/build" -j
done
cmake -S phase4_cuda -B phase4_cuda/build -DCMAKE_BUILD_TYPE=Release -DCMAKE_CUDA_ARCHITECTURES=native
cmake --build phase4_cuda/build -j
bash bench/bench.sh all --threads 4 --ranks 4 --output fp64.json
```

To run selected phases, use the Python runner directly. It always includes Sequential.

```bash
python3 bench/compare.py --phases omp cuda --n 10000 --steps 10 --runs 5 --threads 4
python3 bench/compare.py --phases mpi --n 1025 --steps 4 --ranks 3 --runs 3
```

Use `--seq`, `--omp`, `--mpi`, `--cuda` and `--mpiexec` for custom executable paths.
The shell presets small, large and mpi print a separate JSON document per worker
count. The large sweep repeats a 100,000-body sequential baseline and can be slow.
Use a single configuration with --output. Existing reports are never overwritten.

## Reading a report

| JSON field | Interpretation |
| --- | --- |
| results.PHASE.median_ms | Median wall time over all measured trials |
| results.PHASE.iqr_ms | Q3 − Q1, using inclusive quartiles |
| results.PHASE.interactions_per_s | N × (N − 1) × steps × 1000 / median_ms |
| results.PHASE.speedup_vs_seq | Sequential median / phase median |
| results.cuda.speedup_vs_cpu | Each selected CPU median / CUDA wall median |
| results.cuda.kernel_only | CUDA event interval excluding both copies, diagnostic only |
| trials | Per-run timings, input hash, worker count, checksum, error ratio and GPU metadata where applicable |

A ratio above 1 means the denominator ran faster. The GPU wall timer starts immediately
before uploading the initial state and ends when the result is back in host memory.
All phases exclude process startup, initial allocation, input generation, warm-up,
validation and file I/O. MPI starts from replicated input after the initial broadcast.
These are simulation timings. They exclude application startup and shutdown.

## Correctness and reproducibility

Each trial starts a new process, runs the requested warm-up steps and restores
the input. The runner rotates phase order, checks configuration and input fingerprint,
and compares **every** output snapshot with the first sequential trial. Mass must
match exactly. Each position and velocity component must be finite and satisfy
`abs(actual - reference) <= 1e-12 + 1e-11 * abs(reference)`.
The maximum observed error divided by that bound is recorded. Checksums must
also repeat within each phase. A failure aborts the report. For long trajectories,
investigate divergence before changing tolerances.

Use five or more trials (minimum three). Record the Git revision, compiler versions,
CPU, GPU, thread/rank counts, affinity, power settings and raw JSON together.
Run on AC power, avoid oversubscription and close competing workloads.
FP64 throughput varies by GPU. A speedup below one is a valid outcome.

### Tests without CMake

```bash
g++ -O3 -std=c++17 -ffp-contract=off bench/test_reference.cpp -o /tmp/reference
/tmp/reference
g++ -O3 -std=c++17 -ffp-contract=off phase1_sequential/src/main.cpp -o /tmp/seq
g++ -O3 -std=c++17 -ffp-contract=off -fopenmp phase2_openmp/src/main.cpp -o /tmp/omp
NBODY_SEQ=/tmp/seq NBODY_OMP=/tmp/omp python3 -B bench/test_compare.py -v
```

Set NBODY_MPI and NBODY_CUDA as well to include those binaries. Tests cover
invalid CLI arguments, warm-up reset, uneven partitions, block boundaries, invalid
data and speedup arithmetic. Without NBODY_SEQ only the Python unit tests run.
