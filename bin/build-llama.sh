#!/bin/sh
# Build llama.cpp (Vulkan) in /root/llm/master with patches/ applied in order:
#   01  the Vulkan kernel of PR #32740's full version (pwilkin 808fd1c4). Upstream has the API, the CPU
#       reference and Inkling's graph (#32740, #33016, #33053); without a Vulkan kernel that graph falls
#       back to a materialised bias and the compute buffer is ~10x larger: 3.4 GB at 32K, no 262K at all.
#       Drop it once upstream's Vulkan backend accepts the indexed bias.
#   02  ours: lets Vulkan run 01 with q4_0/q8_0 K/V. 01 allows f16 only, which is 8 GiB of KV at 262K.
#   03  ours: GGML_VK_FA_DEQUANT_KV_MAX_MB caps flash attention's f16 K/V scratch (see run-llama.sh).
# Stop llama.cpp first (llm-mode off): the build needs its memory, and it replaces the running binary.
# Also builds test-flash-attn-indexed-bias; run it to check flash attention on this GPU:
#   /root/llm/master/build/bin/test-flash-attn-indexed-bias   (prints "max error" lines, exits 0)
set -e
REPO=${REPO:-https://github.com/ggml-org/llama.cpp}
REF=${REF:-074f1f3f730c1d17f34645d62c1859c74bedbdd8}   # master, 2026-11-26
JOBS=${JOBS:-4}   # 4 fits beside the ~7 GB of RAM; more can run the console out of memory
mkdir -p /root/llm/master /root/logs
cd /root/llm/master
[ -d .git ] || git init -q
git fetch -q --depth 1 "$REPO" "$REF"
git checkout -q -f --detach FETCH_HEAD
git clean -qfd -e build
for p in "$(dirname "$(readlink -f "$0")")"/../patches/*.patch; do
  [ -e "$p" ] && git apply "$p" && echo "applied $(basename "$p")"
done
cmake -B build -DCMAKE_BUILD_TYPE=Release -DGGML_VULKAN=ON -DGGML_RPC=OFF -DLLAMA_BUILD_TESTS=ON \
  > /root/logs/build.log 2>&1
cmake --build build --config Release -j "$JOBS" --target llama-server test-flash-attn-indexed-bias \
  >> /root/logs/build.log 2>&1
ls -l build/bin/llama-server
