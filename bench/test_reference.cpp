#include "../common/nbody.hpp"

int main() {
    State pair = {{0,0,0,0,0,0,1e12}, {1,0,0,0,0,0,2e12}};
    kick(pair.data(), 0, 2);
    kick(pair.data(), 1, 2);
    drift(pair[0]);
    drift(pair[1]);
    double v = 1.33486/std::pow(1.0+1e-9, 1.5);
    if (std::abs(pair[0].vx-v) > 1e-14 || std::abs(pair[1].vx+v/2) > 1e-14)
        return 1;
    if (std::abs(pair[0].x-0.01*v) > 1e-14 || std::abs(pair[1].x-1+0.005*v) > 1e-14)
        return 1;
    if (pair[0].vy != 0 || pair[1].vz != 0) return 1;
    return fingerprint(initial(257)) == 16506633516383427554ULL ? 0 : 1;
}
