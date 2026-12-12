# Sequential · FP64

The baseline updates velocities in index order, then advances positions. It provides the reference snapshot for every comparison.

After a Release build, run from the repository root on Linux with N, steps and warm-up steps.

```bash
./phase1_sequential/build/nbody_sim 10000 10 1
```

A standalone run prints one diagnostic JSON record. Use the [cross-phase runner](../README.md)
for validated comparisons and Windows instructions. Earlier screenshots predate the shared FP64 workload.
