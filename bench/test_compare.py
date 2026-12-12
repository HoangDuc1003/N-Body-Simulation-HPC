import argparse
import math
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

import compare


class Checks(unittest.TestCase):
    def test_quartiles(self):
        stats = compare.stats([8, 2, 6, 4], 180)
        self.assertEqual(stats["median_ms"], 5)
        self.assertEqual(stats["iqr_ms"], 3)
        self.assertEqual(stats["interactions_per_s"], 36000)

    def test_speedup_uses_wall(self):
        rows = {"seq": [{"wall_ms": 12}]*3, "omp": [{"wall_ms": 6}]*3,
                "cuda": [{"wall_ms": 3, "kernel_ms": 1}]*3}
        gpu = compare.summarize(rows, 300)["cuda"]
        self.assertEqual(gpu["speedup_vs_cpu"], {"seq": 4, "omp": 2})
        self.assertEqual(gpu["kernel_only"]["median_ms"], 1)

    def test_reject_data(self):
        args = argparse.Namespace(n=10, steps=2, warmup=1)
        row = dict(phase="cuda", precision="fp64", seed=42, workers=1, input_hash="abc",
                   kernel_ms=1, wall_ms=2, checksum=1, gpu="fixture", driver=1, runtime=1,
                   **vars(args))
        compare.validate_row(row, "cuda", 1, args, "abc")
        for key, bad in dict(n=11, precision="fp32", input_hash="xyz", wall_ms=0,
                             kernel_ms=math.nan, checksum=math.inf, workers=2).items():
            with self.subTest(key=key), self.assertRaises(ValueError):
                compare.validate_row({**row, key: bad}, "cuda", 1, args, "abc")

    def test_component_checks(self):
        def body(x=1, vx=2):
            return compare.BODY.pack(x, 0, 0, vx, 0, 0, 3)
        for bad in [body(vx=-2), body(x=math.nan), body(x=1.01), b""]:
            with self.assertRaises(ValueError):
                compare.validate_state(bad, body(), 1)


@unittest.skipUnless(os.getenv("NBODY_SEQ"), "set NBODY_SEQ to run binaries")
class Integration(unittest.TestCase):
    def test_invalid_cli(self):
        for phase in ("SEQ", "OMP", "CUDA"):
            exe = os.getenv("NBODY_" + phase)
            if not exe:
                continue
            for args in ["1", "2 0", "2 1 -1", "2x", "2147483648", "2 1 0 junk"]:
                p = subprocess.run([exe] + args.split(), capture_output=True)
                self.assertNotEqual(p.returncode, 0)
                self.assertFalse(p.stdout)

    def test_warmup_and_boundaries(self):
        binaries = {p: Path(os.environ["NBODY_"+p.upper()]) for p in compare.BINARIES
                    if "NBODY_"+p.upper() in os.environ}
        with tempfile.TemporaryDirectory() as tmp:
            for n in (2, 255, 256, 257, 1025):
                with self.subTest(n=n):
                    args = argparse.Namespace(n=n, steps=4, runs=3, threads=2, ranks=2,
                                              phases=list(binaries), mpiexec="mpiexec", **binaries)
                    sums = []
                    for args.warmup in (0, 2):
                        result = compare.collect(args, Path(tmp))
                        sums.append(result["trials"]["seq"][0]["checksum"])
                    self.assertEqual(*sums)


if __name__ == "__main__":
    unittest.main()
