#pragma once
#include "nbody.hpp"

#ifdef NBODY_OPENMP
#include <omp.h>
#ifndef _OPENMP
#error Compile the OpenMP phase with OpenMP enabled
#endif
#endif

inline int simulate(State& bodies, int steps) {
    int n = static_cast<int>(bodies.size());
    int workers = 1;
#ifdef NBODY_OPENMP
    #pragma omp parallel
#endif
    {
#ifdef NBODY_OPENMP
        #pragma omp single
        { workers = omp_get_num_threads(); }
#endif
        for (int s = 0; s < steps; ++s) {
#ifdef NBODY_OPENMP
            #pragma omp for schedule(static)
#endif
            for (int i = 0; i < n; ++i) kick(bodies.data(), i, n);
#ifdef NBODY_OPENMP
            #pragma omp for schedule(static)
#endif
            for (int i = 0; i < n; ++i) drift(bodies[i]);
        }
    }
    return workers;
}

inline int cpu_main(int argc, char** argv, const char* phase) try {
    Options o = parse(argc, argv);
    const State input = initial(o.n);
    State output = input;
    if (o.warmup) {
        simulate(output, o.warmup);
        output = input;
    }
    auto start = Clock::now();
    int workers = simulate(output, o.steps);
    double ms = std::chrono::duration<double, std::milli>(Clock::now()-start).count();
    report(o, input, output, phase, workers, ms);
    return 0;
} catch (const std::exception& e) {
    std::cerr << e.what() << '\n';
    return 1;
}
