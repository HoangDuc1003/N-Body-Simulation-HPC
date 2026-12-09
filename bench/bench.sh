#!/bin/bash
# Benchmark: median of RUNS runs per configuration, plus the velocity checksum of every run.
# Usage: bench/bench.sh small|large|mpi
# Build each phase into phaseX/build first, or point BIN1/BIN2/BIN3 at the executables.
set -e
cd "$(dirname "$0")/.."
RUNS=${RUNS:-5}
BIN1=${BIN1:-phase1_sequential/build/nbody_sim}
BIN2=${BIN2:-phase2_openmp/build/nbody_sim_2}
BIN3=${BIN3:-phase3_mpi/build/nbody_mpi}
MPIRUN=$(command -v mpirun || command -v mpiexec)

# run_cfg "<label>" <command...>: prints every run's time, the median and the checksums
run_cfg() {
    local label=$1; shift
    local times=() sums=()
    for _ in $(seq "$RUNS"); do
        out=$("$@" | tr -d '\r')
        times+=("$(echo "$out" | grep -oE '(Time to run|Total time): [0-9.e+-]+' | grep -oE '[0-9.e+-]+$')")
        sums+=("$(echo "$out" | grep -oE 'Checksum[^:]*: .*' | sed 's/.*: //')")
    done
    median=$(printf '%s\n' "${times[@]}" | sort -g | sed -n "$(( (RUNS + 1) / 2 ))p")
    uniq_sums=$(printf '%s\n' "${sums[@]}" | sort -u)
    printf '%-24s runs: %s\n' "$label" "$(printf '%.3f ' "${times[@]}")"
    printf '%-24s median %.3f s   checksum %s\n' "" "$median" "$uniq_sums"
    [ "$(echo "$uniq_sums" | wc -l)" -eq 1 ] || echo "  !! checksum differs between runs"
    MEDIAN=$median
}

echo "== $(date '+%Y-%m-%d %H:%M')  CPU: $(grep -m1 'model name' /proc/cpuinfo 2>/dev/null | cut -d: -f2 | xargs || echo "${CPU_NAME:-unknown}")"
echo "== $(g++ --version | head -1)   runs per config: $RUNS (median reported)"
echo

case ${1:-small} in
small) # phase 1 vs phase 2, N = 10^4, 10 steps
    N=10000; S=10
    echo "\$ $BIN1 $N $S"; run_cfg "sequential" "$BIN1" $N $S; base=$MEDIAN
    for t in 1 2 4 6 12; do
        echo "\$ OMP_NUM_THREADS=$t $BIN2 $N $S"
        run_cfg "openmp $t thr" env OMP_NUM_THREADS=$t "$BIN2" $N $S
        printf '%-24s speedup vs sequential: %.2fx\n' "" "$(awk "BEGIN{print $base / $MEDIAN}")"
    done ;;
large) # phase 2 strong scaling, N = 10^5, 1 step
    N=100000; S=1
    for t in 1 2 4 6 12; do
        echo "\$ OMP_NUM_THREADS=$t $BIN2 $N $S"
        run_cfg "openmp $t thr" env OMP_NUM_THREADS=$t "$BIN2" $N $S
        [ "$t" = 1 ] && base=$MEDIAN
        printf '%-24s speedup vs 1 thread: %.2fx\n' "" "$(awk "BEGIN{print $base / $MEDIAN}")"
    done ;;
mpi) # phase 3, N = 10^4, 10 steps, P processes on one machine
    N=10000; S=10
    for p in 1 2 4 6; do
        echo "\$ $(basename "$MPIRUN") -n $p $BIN3 $N $S"
        run_cfg "mpi $p proc" "$MPIRUN" -n $p "$BIN3" $N $S
        [ "$p" = 1 ] && base=$MEDIAN
        printf '%-24s speedup vs 1 process: %.2fx\n' "" "$(awk "BEGIN{print $base / $MEDIAN}")"
    done ;;
esac
