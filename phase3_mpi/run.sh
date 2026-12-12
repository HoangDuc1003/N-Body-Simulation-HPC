#!/bin/bash

echo "========================================"
echo "BẮT ĐẦU BIÊN DỊCH DỰ ÁN N-BODY (PHASE 3)"
echo "========================================"

mkdir -p build
cd build
rm -f nbody_mpi
cmake -DCMAKE_BUILD_TYPE=Release ..
make

if [ $? -eq 0 ]; then
    echo "-------------------------------------------"
    echo "BIÊN DỊCH THÀNH CÔNG! ĐANG CHẠY MÔ PHỎNG..."
    echo "-------------------------------------------"
    time mpirun -np ${NP:-4} ./nbody_mpi
else
    echo "----------------------------------------------"
    echo "LỖI BIÊN DỊCH! VUI LÒNG KIỂM TRA LẠI CODE C++."
    echo "----------------------------------------------"
fi
