"""Compare every trial to the first sequential FP64 snapshot."""
import argparse
import json
import math
import os
import platform
import statistics
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

BODY = struct.Struct("=7d")
BINARIES = dict(seq="phase1_sequential/build/nbody_sim",
                omp="phase2_openmp/build/nbody_sim_2",
                mpi="phase3_mpi/build/nbody_mpi",
                cuda="phase4_cuda/build/nbody_cuda")


def validate_state(actual, expected, n):
    if len(actual) != n * BODY.size or len(expected) != len(actual):
        raise ValueError("wrong snapshot size")
    worst = 0
    for i, (a, b) in enumerate(zip(BODY.iter_unpack(actual), BODY.iter_unpack(expected))):
        if a[6] != b[6] or not math.isfinite(a[6]) or a[6] <= 0:
            raise ValueError(f"mass mismatch at body {i}")
        for k in range(6):
            ratio = abs(a[k] - b[k]) / (1e-12 + 1e-11 * abs(b[k]))
            if not math.isfinite(ratio) or ratio > 1:
                raise ValueError(f"body {i}, field {k}: {a[k]} vs {b[k]}")
            worst = max(worst, ratio)
    return worst


def stats(times, work):
    q1, median, q3 = statistics.quantiles(times, n=4, method="inclusive")
    return dict(median_ms=median, q1_ms=q1, q3_ms=q3, iqr_ms=q3-q1,
                interactions_per_s=work * 1000 / median)


def validate_row(row, phase, workers, args, fingerprint):
    required = dict(phase=phase, workers=workers, precision="fp64", seed=42,
                    n=args.n, steps=args.steps, warmup=args.warmup)
    if not isinstance(row, dict) or any(row.get(k) != v for k, v in required.items()):
        raise ValueError(f"wrong configuration for {phase}")
    if not row.get("input_hash") or (fingerprint and row["input_hash"] != fingerprint):
        raise ValueError("input mismatch")
    keys = ["checksum", "wall_ms"]
    if phase == "cuda":
        keys.extend(["kernel_ms", "driver", "runtime"])
        if not row.get("gpu"):
            raise ValueError("missing GPU name")
    for key in keys:
        value = row.get(key)
        if type(value) not in (int, float) or not math.isfinite(value) or value <= 0:
            raise ValueError(f"invalid {key}")


def summarize(rows, work):
    results = {p: stats([r["wall_ms"] for r in trials], work)
               for p, trials in rows.items()}
    for result in results.values():
        result["speedup_vs_seq"] = results["seq"]["median_ms"] / result["median_ms"]
    if "cuda" in rows:
        gpu = results["cuda"]
        gpu["kernel_only"] = stats([r["kernel_ms"] for r in rows["cuda"]], work)
        gpu["speedup_vs_cpu"] = {
            p: r["median_ms"] / gpu["median_ms"] for p, r in results.items() if p != "cuda"}
    return results


def collect(args, folder):
    if min(args.steps, args.threads, args.ranks) < 1 or args.n < 2 or args.warmup < 0 or args.runs < 3:
        raise ValueError("require N>=2, steps/threads/ranks>=1, warmup>=0, runs>=3")
    phases = list(dict.fromkeys(["seq"] + args.phases))
    if "mpi" in phases and args.ranks > args.n:
        raise ValueError("more ranks than bodies")
    rows = {p: [] for p in phases}
    workers = dict(seq=1, omp=args.threads, mpi=args.ranks, cuda=1)
    env = dict(os.environ, OMP_NUM_THREADS=str(args.threads), OMP_DYNAMIC="FALSE")
    reference = fingerprint = None
    for trial in range(args.runs):
        # Rotate starting phase across trials to reduce ordering bias.
        start = trial % len(phases)
        for phase in phases[start:] + phases[:start]:
            path = folder / f"{phase}-{trial}.bin"
            command = [str(getattr(args, phase).resolve()), str(args.n), str(args.steps),
                       str(args.warmup), "--snapshot", str(path)]
            if phase == "mpi":
                command = [args.mpiexec, "-n", str(args.ranks)] + command
            row = json.loads(subprocess.check_output(command, text=True, env=env))
            validate_row(row, phase, workers[phase], args, fingerprint)
            state = path.read_bytes()
            path.unlink()
            if reference is None:
                reference, fingerprint = state, row["input_hash"]
            row["max_error_ratio"] = validate_state(state, reference, args.n)
            if rows[phase] and any(row.get(k) != rows[phase][0].get(k)
                                   for k in ("checksum", "gpu", "driver", "runtime")):
                raise ValueError(f"inconsistent trials for {phase}")
            rows[phase].append(row)
    work = args.n * (args.n-1) * args.steps
    return dict(platform=platform.platform(), cpu=platform.processor(), interactions=work,
                results=summarize(rows, work), trials=rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--phases", choices=list(BINARIES), nargs="+", default=list(BINARIES))
    for phase, binary in BINARIES.items():
        p = Path(binary)
        if sys.platform == "win32":
            p = p.parent / "Release" / (p.name + ".exe")
        parser.add_argument("--" + phase, type=Path, default=p)
    parser.add_argument("--mpiexec", default="mpiexec")
    parser.add_argument("--output", type=Path)
    for name, default in dict(n=10000, steps=10, warmup=1, runs=5, threads=4, ranks=4).items():
        parser.add_argument("--" + name, type=int, default=default)
    args = parser.parse_args()
    try:
        if args.output and args.output.exists():
            raise ValueError("choose a fresh output path")
        with tempfile.TemporaryDirectory() as temp:
            report = collect(args, Path(temp))
        data = json.dumps(report, indent=2, allow_nan=False)
        if args.output:
            with args.output.open("x", encoding="utf-8") as out:
                out.write(data + "\n")
        print(data)
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f"Benchmark aborted: {exc}\n")


if __name__ == "__main__":
    main()
