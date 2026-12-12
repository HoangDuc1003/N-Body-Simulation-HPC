#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
run_compare() {
    "${PYTHON:-python3}" -B bench/compare.py --runs "${RUNS:-5}" \
        --seq "${BIN1:-phase1_sequential/build/nbody_sim}" \
        --omp "${BIN2:-phase2_openmp/build/nbody_sim_2}" \
        --mpi "${BIN3:-phase3_mpi/build/nbody_mpi}" \
        --cuda "${BIN4:-phase4_cuda/build/nbody_cuda}" "$@"
}
mode=${1:-small}
if (( $# )); then shift; fi
case "$mode" in
    all) run_compare "$@" ;;
    cuda) run_compare --phases cuda "$@" ;;
    small|large)
        workload=(--n 10000 --steps 10)
        if [[ $mode == large ]]; then workload=(--n 100000 --steps 1); fi
        for t in 1 2 4 6 12; do
            run_compare --phases omp "${workload[@]}" --threads "$t" "$@"
        done ;;
    mpi)
        for p in 1 2 4 6; do
            run_compare --phases mpi --ranks "$p" "$@"
        done ;;
    *) echo 'usage: bench.sh small|large|mpi|cuda|all' >&2; exit 2 ;;
esac
