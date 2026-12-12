# MPI · FP64

Each rank holds a complete state and updates a contiguous subset. The first (N modulo rank count) partitions get one additional body. MPI_Allgatherv synchronizes each step. The timer reports the slowest rank.

After a Release build, run from the repository root on Linux with N, steps and warm-up steps.

```bash
mpiexec -n 4 ./phase3_mpi/build/nbody_mpi 10000 10 1
```

A standalone run prints one diagnostic JSON record. Use the [cross-phase runner](../README.md)
for validated comparisons and Windows instructions. Earlier screenshots predate the shared FP64 workload.
