#!/bin/bash
set -e
B=/tmp/cpb/CPPminer-main
C=/usr/local/corex-4.5.0.20260619
P=/tmp/cpb/build
INC="-I$B/include -I$B/src/common -I$B/src/cpu -I$B/src/cuda -I$B/src/cuda/cutlass -I$B/third_party/blake3 -I$B/third_party/cutlass_override -I$B/src/qpow/cuda -I$B/src/qpow/include -I$B/third_party/cutlass/include -I$B/third_party/cutlass/examples/35_gemm_softmax -I$B/third_party/cutlass/tools/util/include"
DEFS="-DCP_ENABLE_CUDA=1 -DCP_ENABLE_CUBLAS=1 -DCP_ENABLE_CPU=0 -DCP_ENABLE_OPENCL=0 -DCP_ENABLE_ONEDNN=0 -DCP_ENABLE_WGPU=0 -DCP_ENABLE_HEXAGON=0 -DCP_ENABLE_INTEL_NPU=0"
cd "$B"
echo "=== cutlass gemm ==="
$C/bin/clang++ $INC $DEFS -O3 -std=c++17 -w -fPIC -x ivcore -c src/cuda/cp_cutlass_gemm.cu -o "$P/obj/src_cuda_cp_cutlass_gemm.cu.o"
echo "=== qpow cuda ==="
$C/bin/clang++ $INC $DEFS -O3 -std=c++17 -w -fPIC -x ivcore -c src/qpow/cuda/cp_qpow_cuda.cu -o "$P/obj/src_qpow_cuda_cp_qpow_cuda.cu.o"
echo "=== avx2 ==="
$C/bin/clang++ $INC $DEFS -O3 -mavx2 -std=c++17 -w -c src/qpow/cpu/simd_avx2.cpp -o "$P/obj/simd_avx2.o"
echo "=== link ==="
$C/bin/clang++ -o "$P/cppminer_cublas" "$P"/obj/*.o "$B/rust/cp-proof-ffi/target/release/libcp_proof_ffi.a" -L"$C/lib64" -lcudart -lcublas -lpthread -ldl -lm
ls -l "$P/cppminer_cublas"
echo BUILD_DONE
