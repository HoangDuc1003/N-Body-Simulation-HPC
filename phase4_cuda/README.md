# 🚀 N-Body Simulation - Phase 4: CUDA

> **Status: GPU result not yet re-measured.** The old figure "1,000,000 bodies in 0.055 s" was a measurement
> mistake and has been withdrawn (see below).

## What was wrong with the old run

The screenshot from the first run is kept here as a record:

<div align="center">
  <img src="docs/benchmark_p4_1.png" alt="Old CUDA run: Total GPU time 0 seconds" width="70%" />
</div>

1. **No kernel ran.** The program printed `Total GPU time: 0 seconds`; the 0.055 s was the `real` time of the whole
   program starting and exiting. The old code checked no CUDA error, so a missing driver or device went unnoticed.
   A physical bound rules the number out too: 10 steps × 10¹² interactions in 0.055 s would be about
   3.6 × 10¹⁵ FLOP/s, far above any single GPU.
2. **Float overflow.** The old kernel computed `G * m_i * m_j` in `float` with masses up to 10³⁰, about
   6.7 × 10⁴⁹, which is above the float maximum of 3.4 × 10³⁸.
3. **Watchdog.** On Windows/WSL the display driver stops kernels that run longer than about 2 s. One force pass
   over 10⁶ bodies on a laptop GPU takes longer than that.

## What the code does now

`src/main.cu` keeps the design (one thread per body, `rsqrtf`) and:

* checks every CUDA call and every kernel launch;
* computes the acceleration `G * m_j / r³` as phases 1 and 2 do, so nothing overflows;
* splits each force pass into launches that stay under the watchdog;
* times every step with CUDA events and reports the mean without the warm-up step;
* compares 64 bodies with a double-precision CPU sum and prints `PASS` or `FAIL`.

## Build and run

```bash
nvidia-smi                                   # must list the GPU (inside WSL too)
nvcc -O3 -use_fast_math -arch=native src/main.cu -o nbody_cuda
./nbody_cuda 1000000 3                       # N, steps
```

A GPU time will be added to the main README only from a run whose last lines say `PASS`.
