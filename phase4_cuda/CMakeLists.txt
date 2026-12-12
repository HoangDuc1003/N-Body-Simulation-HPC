cmake_minimum_required(VERSION 3.18)

project(nbody_cuda_simulation LANGUAGES CXX CUDA)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CUDA_STANDARD 17)

add_executable(nbody_cuda src/main.cu)

set_target_properties(nbody_cuda PROPERTIES CUDA_STANDARD_REQUIRED YES)
target_compile_options(nbody_cuda PRIVATE --fmad=false)
