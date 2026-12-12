#include <cuda_runtime.h>
#include "../../common/nbody.hpp"
#include <sstream>
#include <charconv>
#include <cstring>
#include <iomanip>
#include <iostream>
#include <string>

#define CUDA(call) checked((call), #call, __LINE__)
void checked(cudaError_t status, const char* expression, int line) {
    if (status != cudaSuccess)
        throw std::runtime_error(std::to_string(line) + " " + expression + ": " +
                                 cudaGetErrorString(status));
}

__global__ void calculateForces(Body* bodies, int n) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) kick(bodies, i, n);
}

__global__ void updatePositions(Body* bodies, int n) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) drift(bodies[i]);
}

void simulate(Body* d, int n, int steps) {
    int blocks = 1 + (n-1)/256;
    for (int s = 0; s < steps; ++s) {
        calculateForces<<<blocks, 256>>>(d, n);
        CUDA(cudaGetLastError());
        updatePositions<<<blocks, 256>>>(d, n);
        CUDA(cudaGetLastError());
    }
}

int main(int argc, char** argv) try {
    const Options o = parse(argc, argv);
    const int n = o.n, steps = o.steps, warmup = o.warmup;
    cudaDeviceProp gpu{};
    CUDA(cudaGetDeviceProperties(&gpu, 0));
    int driver, runtime;
    CUDA(cudaDriverGetVersion(&driver));
    CUDA(cudaRuntimeGetVersion(&runtime));
    auto input = initial(n);
    std::vector<Body> output(n);
    size_t bytes = input.size()*sizeof(Body);
    Body* d = nullptr;
    cudaEvent_t start, stop;
    CUDA(cudaMalloc(&d, bytes));
    CUDA(cudaEventCreate(&start));
    CUDA(cudaEventCreate(&stop));
    if (warmup) {
        CUDA(cudaMemcpy(d, input.data(), bytes, cudaMemcpyHostToDevice));
        simulate(d, n, warmup);
        CUDA(cudaDeviceSynchronize());
    }
    auto begin = Clock::now();
    CUDA(cudaMemcpy(d, input.data(), bytes, cudaMemcpyHostToDevice));
    CUDA(cudaEventRecord(start));
    simulate(d, n, steps);
    CUDA(cudaEventRecord(stop));
    CUDA(cudaEventSynchronize(stop));
    float ms = 0;
    CUDA(cudaEventElapsedTime(&ms, start, stop));
    CUDA(cudaMemcpy(output.data(), d, bytes, cudaMemcpyDeviceToHost));
    double wall = std::chrono::duration<double, std::milli>(Clock::now()-begin).count();
    CUDA(cudaEventDestroy(stop));
    CUDA(cudaEventDestroy(start));
    CUDA(cudaFree(d));
    if (!std::isfinite(ms) || ms <= 0) throw std::runtime_error("invalid CUDA time");
    std::ostringstream extra;
    extra << std::setprecision(17) << ",\"gpu\":" << std::quoted(gpu.name)
          << ",\"driver\":" << driver << ",\"runtime\":" << runtime
          << ",\"kernel_ms\":" << ms;
    report(o, input, output, "cuda", 1, wall, extra.str());
    return 0;
} catch (const std::exception& e) {
    std::cerr << e.what() << '\n';
    return 1;
}
