#pragma once
#include <charconv>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <limits>
#include <random>
#include <stdexcept>
#include <string>
#include <vector>

struct Body {
    double x, y, z, vx, vy, vz, mass;
};
static_assert(sizeof(Body) == 56 && std::numeric_limits<double>::is_iec559);
using State = std::vector<Body>;
using Clock = std::chrono::steady_clock;

struct Options {
    int n = 10000, steps = 10, warmup = 1;
    const char* snapshot = nullptr;
};

inline int number(const char* arg, int minimum) {
    int value;
    auto end = arg + std::strlen(arg);
    auto result = std::from_chars(arg, end, value);
    if (result.ec != std::errc{} || result.ptr != end || value < minimum)
        throw std::invalid_argument("expected N>=2, steps>=1, warmup>=0");
    return value;
}

inline Options parse(int argc, char** argv) {
    Options o;
    if (argc > 4 && !(argc == 6 && std::string(argv[4]) == "--snapshot"))
        throw std::invalid_argument("usage: program [N [steps [warmup [--snapshot FILE]]]]");
    if (argc > 1) o.n = number(argv[1], 2);
    if (argc > 2) o.steps = number(argv[2], 1);
    if (argc > 3) o.warmup = number(argv[3], 0);
    if (argc == 6) o.snapshot = argv[5];
    return o;
}

inline State initial(int n) {
    // Exact integer-to-double conversion avoids library-specific distributions.
    std::mt19937 rng(42);
    auto pos = [&]() { return (double(rng()) - 2147483648.0) * 0.5; };
    State bodies(n);
    for (auto& b : bodies)
        b = {pos(), pos(), pos(), 0, 0, 0, (double(rng()) + 1.0) * 0x1p67};
    return bodies;
}

#ifdef __CUDACC__
#define NBODY_HD __host__ __device__
#else
#define NBODY_HD
#endif

// During this pass only the owning thread writes velocity. Positions stay fixed.
NBODY_HD inline void kick(Body* bodies, int i, int n) {
    Body& b = bodies[i];
    double ax = 0, ay = 0, az = 0;
    for (int j = 0; j < n; ++j) {
        if (i == j) continue;
        const Body& other = bodies[j];
        double dx = other.x-b.x, dy = other.y-b.y, dz = other.z-b.z;
        double r2 = dx*dx + dy*dy + dz*dz + 1e-9;
        double a = (6.67430e-11 * other.mass) / (r2 * sqrt(r2));
        ax += a*dx;
        ay += a*dy;
        az += a*dz;
    }
    b.vx += ax*0.01;
    b.vy += ay*0.01;
    b.vz += az*0.01;
}

NBODY_HD inline void drift(Body& b) {
    b.x += b.vx*0.01;
    b.y += b.vy*0.01;
    b.z += b.vz*0.01;
}
#undef NBODY_HD

inline std::uint64_t fingerprint(const State& data) {
    auto p = reinterpret_cast<const unsigned char*>(data.data());
    std::uint64_t hash = 14695981039346656037ULL;
    for (std::size_t i = 0; i < data.size()*sizeof(Body); ++i)
        hash = (hash ^ p[i])*1099511628211ULL;
    return hash;
}

inline void report(const Options& o, const State& input, const State& output,
                   const char* phase, int workers, double wall_ms,
                   const std::string& extra = "") {
    double sum = 0;
    for (const Body& b : output) {
        if (!std::isfinite(b.x) || !std::isfinite(b.y) || !std::isfinite(b.z)
            || !std::isfinite(b.mass) || b.mass <= 0)
            throw std::runtime_error("invalid body");
        sum += std::abs(b.vx) + std::abs(b.vy) + std::abs(b.vz);
    }
    if (!std::isfinite(sum) || sum <= 0 || !std::isfinite(wall_ms) || wall_ms <= 0)
        throw std::runtime_error("invalid checksum or time");
    if (o.snapshot) {
        std::ofstream file;
        file.exceptions(std::ios::badbit | std::ios::failbit);
        file.open(o.snapshot, std::ios::binary);
        file.write(reinterpret_cast<const char*>(output.data()), output.size()*sizeof(Body));
        file.close();
    }
    std::cout << std::setprecision(17)
              << "{\"phase\":\"" << phase << "\",\"precision\":\"fp64\",\"seed\":42"
              << ",\"input_hash\":\"" << fingerprint(input) << "\",\"workers\":" << workers
              << ",\"n\":" << o.n << ",\"steps\":" << o.steps << ",\"warmup\":" << o.warmup
              << ",\"wall_ms\":" << wall_ms << ",\"checksum\":" << sum << extra << "}\n";
}
