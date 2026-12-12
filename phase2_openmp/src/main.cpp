#define NBODY_OPENMP
#include "../../common/cpu.hpp"

int main(int argc, char** argv) {
    return cpu_main(argc, argv, "omp");
}
