# OpenMP · FP64

One parallel region spans the simulation. Static work sharing balances the equal-length force loops. Implicit barriers separate velocity and position updates.

After a Release build, run from the repository root on Linux with N, steps and warm-up steps.

```bash
OMP_NUM_THREADS=4 ./phase2_openmp/build/nbody_sim_2 10000 10 1
```

A standalone run prints one diagnostic JSON record. Use the [cross-phase runner](../README.md)
for validated comparisons and Windows instructions. Earlier screenshots predate the shared FP64 workload.
