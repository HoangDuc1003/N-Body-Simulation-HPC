#include <mpi.h>
#include "../../common/nbody.hpp"

int main(int argc, char** argv) {
    MPI_Init(&argc, &argv);
    int ranks, rank;
    MPI_Comm_size(MPI_COMM_WORLD, &ranks);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    try {
        Options o = parse(argc, argv);
        if (o.n < ranks) throw std::invalid_argument("N must be >= rank count");
        std::vector<int> counts(ranks), offsets(ranks);
        for (int r = 0, pos = 0; r < ranks; ++r) {
            offsets[r] = pos;
            counts[r] = o.n/ranks + (r < o.n%ranks);
            pos += counts[r];
        }
        MPI_Datatype body;
        MPI_Type_contiguous(7, MPI_DOUBLE, &body);
        MPI_Type_commit(&body);
        State input = rank == 0 ? initial(o.n) : State(o.n);
        MPI_Bcast(input.data(), o.n, body, 0, MPI_COMM_WORLD);
        State output = input;
        int first = offsets[rank], last = first + counts[rank];
        auto simulate = [&](int steps) {
            for (int s = 0; s < steps; ++s) {
                for (int i = first; i < last; ++i) kick(output.data(), i, o.n);
                for (int i = first; i < last; ++i) drift(output[i]);
                MPI_Allgatherv(MPI_IN_PLACE, 0, body, output.data(), counts.data(),
                               offsets.data(), body, MPI_COMM_WORLD);
            }
        };
        simulate(o.warmup);
        output = input;
        MPI_Barrier(MPI_COMM_WORLD);
        double start = MPI_Wtime();
        simulate(o.steps);
        double local = 1000*(MPI_Wtime()-start), ms = 0;
        MPI_Reduce(&local, &ms, 1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD);
        if (rank == 0) report(o, input, output, "mpi", ranks, ms);
        MPI_Type_free(&body);
    } catch (const std::exception& e) {
        if (rank == 0) std::cerr << e.what() << '\n';
        MPI_Abort(MPI_COMM_WORLD, 1);
        return 1;
    }
    MPI_Finalize();
    return 0;
}
