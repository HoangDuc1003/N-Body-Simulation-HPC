# CUDA · FP64

Each target has one thread. Force and position kernels execute in stream order. CUDA events measure the kernel sequence. The wall clock includes both transfers. Failed CUDA calls or invalid measurements produce no timing record.

After a Release build, run from the repository root on Linux with N, steps and warm-up steps.

```bash
./phase4_cuda/build/nbody_cuda 10000 10 1
```

A standalone run prints one diagnostic JSON record. Use the [cross-phase runner](../README.md)
for validated comparisons and Windows instructions. Earlier screenshots predate the shared FP64 workload.
