#!/bin/bash
set -e
B=/tmp/cpb/CPPminer-main
C=/usr/local/corex-4.5.0.20260619
P=/tmp/cpb/build
mkdir -p "$P/obj" "$B/third_party/blake3"
echo "=== blake3 ==="
python3 - <<'PY'
import urllib.request,os,ssl,time
ctx=ssl._create_unverified_context()
bases=['https://cdn.jsdelivr.net/gh/BLAKE3-team/BLAKE3@1.8.5/c/',
       'https://raw.githubusercontent.com/BLAKE3-team/BLAKE3/1.8.5/c/']
files='blake3.c blake3.h blake3_dispatch.c blake3_portable.c blake3_impl.h blake3_sse2.c blake3_sse41.c blake3_avx2.c blake3_avx512.c blake3_neon.c'.split()
d='/tmp/cpb/CPPminer-main/third_party/blake3'
op=urllib.request.build_opener(urllib.request.HTTPSHandler(context=ctx))
for f in files:
    p=os.path.join(d,f)
    if os.path.exists(p) and os.path.getsize(p)>100: continue
    ok=False
    for b in bases:
        for t in range(3):
            try:
                r=urllib.request.Request(b+f); r.add_header('User-Agent','Mozilla/5.0')
                data=op.open(r,timeout=45).read()
                if len(data)>100:
                    open(p,'wb').write(data); ok=True; break
            except Exception as e:
                time.sleep(1)
        if ok: break
    if not ok: raise SystemExit('blake3 fetch failed '+f)
print('blake3 ok')
PY
echo "=== cutlass ==="
python3 - <<'PY'
import urllib.request,zipfile,io,shutil,os
u='https://codeload.github.com/NVIDIA/cutlass/zip/refs/tags/v2.11.0'
r=urllib.request.Request(u); r.add_header('User-Agent','Mozilla/5.0')
d=urllib.request.urlopen(r,timeout=600).read()
z=zipfile.ZipFile(io.BytesIO(d)); z.extractall('/tmp/cpb')
dst='/tmp/cpb/CPPminer-main/third_party/cutlass'
shutil.rmtree(dst,ignore_errors=True); shutil.move('/tmp/cpb/cutlass-2.11.0',dst)
print('cutlass ok',os.path.exists(dst+'/include/cutlass/cutlass.h'))
PY
INC="-I$B/include -I$B/src/common -I$B/src/cpu -I$B/src/cuda -I$B/src/cuda/cutlass -I$B/third_party/blake3 -I$B/third_party/cutlass_override -I$B/src/qpow/include -I$B/third_party/cutlass/include -I$B/third_party/cutlass/examples/35_gemm_softmax -I$B/third_party/cutlass/tools/util/include"
DEFS="-DCP_ENABLE_CUDA=1 -DCP_ENABLE_CUBLAS=1 -DCP_ENABLE_CPU=0 -DCP_ENABLE_OPENCL=0 -DCP_ENABLE_ONEDNN=0 -DCP_ENABLE_WGPU=0 -DCP_ENABLE_HEXAGON=0 -DCP_ENABLE_INTEL_NPU=0"
CXXFLAGS="$INC $DEFS -O3 -std=c++17 -w -fPIC"
CCXX=$C/bin/clang++
CC=$C/bin/clang
echo "=== cxx sources ==="
for f in src/common/main.cpp src/common/cp_options.cpp src/common/cp_diagnostics.cpp src/common/cp_backend_setup.cpp src/common/cp_pool_session.cpp src/common/cp_tcp.cpp src/common/cp_util.cpp src/common/cp_json_frame.cpp src/common/cp_pool.cpp src/common/cp_pool_notify.cpp src/common/cp_job_ctrl.cpp src/common/cp_mine.cpp src/common/cp_fee.cpp src/common/cp_algo.cpp src/common/cp_qpow_pool.cpp src/common/cp_qpow_mine.cpp src/common/cp_share_queue.cpp src/common/cp_state.cpp src/common/cp_api.cpp src/common/cp_worker.cpp src/qpow/cpu/miner.cpp src/cuda/cp_cuda_worker.cpp; do
  o=$P/obj/$(echo "$f" | tr '/' '_').o
  $CCXX $CXXFLAGS -c "$B/$f" -o "$o"
  echo "ok $f"
done
echo "=== c sources ==="
$CC $INC $DEFS -O3 -w -c "$B/src/common/cp_noise.c" -o "$P/obj/cp_noise.o"
$CC -I"$B/third_party/blake3" -O3 -w -msse2 -c "$B/third_party/blake3/blake3.c" -o "$P/obj/blake3.o"
$CC -I"$B/third_party/blake3" -O3 -w -msse2 -c "$B/third_party/blake3/blake3_dispatch.c" -o "$P/obj/blake3_dispatch.o"
$CC -I"$B/third_party/blake3" -O3 -w -msse2 -c "$B/third_party/blake3/blake3_portable.c" -o "$P/obj/blake3_portable.o"
$CC -I"$B/third_party/blake3" -O3 -w -msse2 -c "$B/third_party/blake3/blake3_sse2.c" -o "$P/obj/blake3_sse2.o"
$CC -I"$B/third_party/blake3" -O3 -w -msse4.1 -c "$B/third_party/blake3/blake3_sse41.c" -o "$P/obj/blake3_sse41.o"
$CC -I"$B/third_party/blake3" -O3 -w -mavx2 -c "$B/third_party/blake3/blake3_avx2.c" -o "$P/obj/blake3_avx2.o"
$CC -I"$B/third_party/blake3" -O3 -w -mavx512f -mavx512vl -c "$B/third_party/blake3/blake3_avx512.c" -o "$P/obj/blake3_avx512.o"
echo "=== cuda sources ==="
for f in src/cuda/cp_gpu.cu src/cuda/cp_cutlass_gemm.cu src/qpow/cuda/cp_qpow_cuda.cu; do
  o=$P/obj/$(echo "$f" | tr '/' '_').o
  $CCXX $CXXFLAGS -x ivcore -c "$B/$f" -o "$o"
  echo "ok $f"
done
echo "=== avx2 object ==="
$CCXX $INC $DEFS -O3 -mavx2 -std=c++17 -w -c "$B/src/qpow/cpu/simd_avx2.cpp" -o "$P/obj/simd_avx2.o"
echo "=== link ==="
$CCXX -o "$P/cppminer_cublas" $P/obj/*.o "$B/rust/cp-proof-ffi/target/release/libcp_proof_ffi.a" -L"$C/lib64" -lcudart -lcublas -lpthread -ldl -lm
ls -l "$P/cppminer_cublas"
echo BUILD_DONE
