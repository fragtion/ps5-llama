#!/bin/sh
# Qwen4-35B-A3B with MTP drafting at a 200,000-token context: the same model files as run-llama-qwen4.sh, which
# explains the other flags. Code and agent work generate faster, free-form writing slower (README).
#  -c 200000                  drafting loads the model's MTP layer (~475 MB) and its own K/V, so 262K doesn't fit
#  -ub 256 -b 512             smaller compute buffers than the default setup: 200K needs the memory, prompts read slower
#  sysctl                     200K also needs the kernel's reserve cut from 128 to 48 MB and more use of zram. This script
#                             sets that when it starts; run-llama.sh puts the old values back when another mode starts
#  --spec-draft-n-max 2       3 drafts are slower on everything but code
#  --spec-draft-sampling probabilistic   at temperature 1.0 more drafts are accepted than with the default, greedy
#  --alias qwen4-drafting     its own name, so clients can tell which setup is running
cd /root/llm/master
LD_LIBRARY_PATH=/root/llm/master/build/bin
export LD_LIBRARY_PATH
GGML_VK_ALLOW_SYSMEM_FALLBACK=1
# Cap llama.cpp's f16 K/V scratch for flash attention (patches/01). Uncapped it grows with the context
# and never shrinks. Up to ~32K of context prompt reads keep the faster path.
GGML_VK_FA_DEQUANT_KV_MAX_MB=128
export GGML_VK_ALLOW_SYSMEM_FALLBACK GGML_VK_FA_DEQUANT_KV_MAX_MB
# without kho=off (README) there isn't the memory for this: run the default setup instead
if ! grep -qw kho=off /proc/cmdline || [ "$(awk '$1=="nr_free_cma"{print $2}' /proc/vmstat)" != 0 ]; then
  echo "run-llama-qwen4-drafting.sh: kho=off is not in effect, starting qwen4 without drafting"
  echo qwen4 > /run/llm-mode
  exec /root/bin/run-llama-qwen4.sh
fi
V="vm.min_free_kbytes vm.watermark_boost_factor vm.swappiness vm.page-cluster"
[ -s /run/llm-sysctl ] || sysctl $V > /run/llm-sysctl
sysctl -q -w vm.min_free_kbytes=49152 vm.watermark_boost_factor=0 vm.swappiness=180 vm.page-cluster=0
exec ./build/bin/llama-server \
  -m /root/models/Qwen4-35B-A3B-UD-IQ2_XXS-00001-of-00002.gguf --alias qwen4-drafting \
  -ngl 99 -fit off -lm mmap -lzm on \
  -np 1 -fa on -c 200000 -ctk q4_0 -ctv q4_0 -ub 256 -b 512 --cache-ram 0 --ctx-checkpoints 1 \
  --spec-type draft-mtp --spec-draft-n-max 2 --spec-draft-sampling probabilistic \
  -ctkd q4_0 -ctvd q4_0 --spec-draft-n-ubatch 64 \
  --jinja \
  --host 0.0.0.0 --port 1234 \
  --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0
