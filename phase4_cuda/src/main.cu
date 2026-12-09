// Phase 4 (CUDA) - benchmark that can be trusted.
// Changes vs phase4_cuda/src/main.cu (kernel logic kept: one thread per body, rsqrtf, AoS Body):
//  1. Every CUDA call and kernel launch is checked. The old run printed "Total GPU time: 0 seconds":
//     no kernel ran, nothing reported why, and 0.055 s was the run time of the whole program.
//  2. The kernel accumulates acceleration G*m_j/r^3 (as phase 1/2 do). The old G*m_i*m_j with masses
//     up to 1e30 is ~6.7e49, above the float limit 3.4e38, so every velocity became inf/NaN.
//  3. The force pass runs in launches of CHUNK bodies, so one launch stays far below the ~2 s
//     Windows/WSL display watchdog (TDR) that kills long kernels.
//  4. N, steps and chunk come from argv; each step is timed with CUDA events; 64 bodies are
//     checked against a double-precision CPU reference.
// Build: nvcc -O3 -use_fast_math -arch=native main.cu -o nbody_cuda
// Run:   ./nbody_cuda 1000000 3        (N, steps, optional bodies per launch)
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <random>
#include <vector>
#include <cuda_runtime.h>

#define CUDA_CHECK(call)                                                                  \
    do {                                                                                  \
        cudaError_t err_ = (call);                                                        \
        if (err_ != cudaSuccess) {                                                        \
            fprintf(stderr, "CUDA error at %s:%d: %s\n  in %s\n", __FILE__, __LINE__,     \
                    cudaGetErrorString(err_), #call);                                     \
            exit(1);                                                                      \
        }                                                                                 \
    } while (0)

struct Body {
    float x, y, z;
    float vx, vy, vz;
    float mass;
};

const float G = 6.67430e-11f;
const float SOFTENING = 1e-9f;
const float dt = 0.01f;

__global__ void calculateForces(Body* bodies, int N, int first, int count) {
    int i = first + blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= first + count) return;

    float ax = 0.0f, ay = 0.0f, az = 0.0f;
    Body my_body = bodies[i];
    for (int j = 0; j < N; ++j) {
        Body other_body = bodies[j];

        float dx = other_body.x - my_body.x;
        float dy = other_body.y - my_body.y;
        float dz = other_body.z - my_body.z;

        float distSqr = dx * dx + dy * dy + dz * dz + SOFTENING;
        float invDist = rsqrtf(distSqr);
        float invDist3 = invDist * invDist * invDist;

        float s = G * other_body.mass * invDist3;  // acceleration / distance; i == j adds 0
        ax += s * dx;
        ay += s * dy;
        az += s * dz;
    }

    bodies[i].vx += ax * dt;
    bodies[i].vy += ay * dt;
    bodies[i].vz += az * dt;
}

__global__ void updatePositions(Body* bodies, int N) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= N) return;

    bodies[i].x += bodies[i].vx * dt;
    bodies[i].y += bodies[i].vy * dt;
    bodies[i].z += bodies[i].vz * dt;
}

void initBodies(std::vector<Body>& bodies) {
    std::mt19937 gen(42);
    std::uniform_real_distribution<float> dist(-1e9f, 1e9f);
    std::uniform_real_distribution<float> mass_dist(1e20f, 1e30f);
    for (auto& b : bodies) {
        b.x = dist(gen); b.y = dist(gen); b.z = dist(gen);
        b.vx = 0.0f; b.vy = 0.0f; b.vz = 0.0f;
        b.mass = mass_dist(gen);
    }
}

int main(int argc, char** argv) {
    const int N = argc > 1 ? atoi(argv[1]) : 1000000;
    const int STEPS = argc > 2 ? atoi(argv[2]) : 3;
    int CHUNK = argc > 3 ? atoi(argv[3]) : 0;  // bodies per force launch, 0 = auto
    const int TPB = 256;
    if (N < 2 || STEPS < 1 || CHUNK < 0) {
        fprintf(stderr, "usage: %s [N>=2] [steps>=1] [chunk>=0, 0 = auto]\n", argv[0]);
        return 1;
    }

    int dev = 0;
    cudaDeviceProp prop;
    CUDA_CHECK(cudaGetDevice(&dev));
    CUDA_CHECK(cudaGetDeviceProperties(&prop, dev));
    printf("GPU: %s (%d SMs, compute capability %d.%d)\n", prop.name, prop.multiProcessorCount,
           prop.major, prop.minor);
    // Two waves of threads per launch: fills the GPU, and one launch stays well under the watchdog.
    if (CHUNK == 0) CHUNK = std::max(32768, 2 * prop.multiProcessorCount * prop.maxThreadsPerMultiProcessor);
    printf("N = %d bodies, %d steps, %d bodies per force launch\n", N, STEPS, CHUNK);

    std::vector<Body> h_bodies(N), h_step0(N);
    initBodies(h_bodies);
    const size_t bytes = (size_t)N * sizeof(Body);

    Body* d_bodies = nullptr;
    CUDA_CHECK(cudaMalloc(&d_bodies, bytes));
    CUDA_CHECK(cudaMemcpy(d_bodies, h_bodies.data(), bytes, cudaMemcpyHostToDevice));

    cudaEvent_t start, stop;
    CUDA_CHECK(cudaEventCreate(&start));
    CUDA_CHECK(cudaEventCreate(&stop));
    std::vector<float> ms(STEPS);

    for (int step = 0; step < STEPS; ++step) {
        CUDA_CHECK(cudaEventRecord(start));
        for (int first = 0; first < N; first += CHUNK) {
            int count = std::min(CHUNK, N - first);
            calculateForces<<<(count + TPB - 1) / TPB, TPB>>>(d_bodies, N, first, count);
            CUDA_CHECK(cudaGetLastError());
        }
        updatePositions<<<(N + TPB - 1) / TPB, TPB>>>(d_bodies, N);
        CUDA_CHECK(cudaGetLastError());
        CUDA_CHECK(cudaEventRecord(stop));
        CUDA_CHECK(cudaEventSynchronize(stop));  // a crashed or killed kernel fails here
        CUDA_CHECK(cudaEventElapsedTime(&ms[step], start, stop));
        printf("step %d: %.3f s\n", step, ms[step] / 1000.0f);
        if (step == 0)
            CUDA_CHECK(cudaMemcpy(h_step0.data(), d_bodies, bytes, cudaMemcpyDeviceToHost));
    }

    // Check: after step 0, v = a(x0) * dt. Compare a with a double-precision CPU sum for 64 bodies.
    double worst = 0.0;
    for (int k = 0; k < 64; ++k) {
        int i = (int)((long long)k * (N - 1) / 63);
        double ax = 0, ay = 0, az = 0;
        for (int j = 0; j < N; ++j) {
            double dx = (double)h_bodies[j].x - h_bodies[i].x;
            double dy = (double)h_bodies[j].y - h_bodies[i].y;
            double dz = (double)h_bodies[j].z - h_bodies[i].z;
            double d2 = dx * dx + dy * dy + dz * dz + SOFTENING;
            double s = (double)G * h_bodies[j].mass / (d2 * sqrt(d2));
            ax += s * dx; ay += s * dy; az += s * dz;
        }
        double gx = h_step0[i].vx / dt, gy = h_step0[i].vy / dt, gz = h_step0[i].vz / dt;
        double ref = sqrt(ax * ax + ay * ay + az * az);
        double err = sqrt((gx - ax) * (gx - ax) + (gy - ay) * (gy - ay) + (gz - az) * (gz - az));
        double rel = std::isfinite(err) ? err / ref : INFINITY;  // a NaN velocity must fail the check
        worst = std::max(worst, rel);
    }
    bool ok = worst < 1e-2;
    printf("check vs CPU double (64 bodies): max relative error %.2e -> %s\n", worst, ok ? "PASS" : "FAIL");

    // Mean over steps after the first (warm-up), or the only step.
    double sum = 0;
    int from = STEPS > 1 ? 1 : 0;
    for (int s = from; s < STEPS; ++s) sum += ms[s];
    double sec = sum / 1000.0 / (STEPS - from);
    double pairs = (double)N * N;
    printf("mean time per step: %.3f s | %.2f x 10^9 interactions/s | %.0f GFLOP/s (20 FLOP/interaction)\n",
           sec, pairs / sec / 1e9, pairs * 20 / sec / 1e9);

    CUDA_CHECK(cudaFree(d_bodies));
    return ok ? 0 : 2;
}
