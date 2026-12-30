#!/bin/sh
# Qwen4-35B-A3B (35B total, 3B active) at unsloth's UD-IQ2_XXS, text only, at the full 262,144-token
# context, on this PS5 alone. llama-server is the API: OpenAI-compatible on :1234, with tool calls and its
# web UI. The dashboard reads the flags below from this file, so keep the model path literal.
# The model is two files: give -m the first, llama.cpp finds the second beside it.
#  GGML_VK_ALLOW_SYSMEM_FALLBACK=1, -ngl 99 -fit off
#                             every layer on the GPU. The weights don't fit the 8 GiB carve-out, so they
#                             spill into GTT (system RAM the GPU maps) and the GPU still does all the math.
#                             Experts on the CPU instead run ~5x slower
#  -lm mmap -lzm on           the second file is one 11 GB per-layer embedding table; mmap it and read
#                             rows from disk as they're needed (the PS5's Vulkan device reports no mmap,
#                             so llama.cpp's default turns this off)
#  -c 262144 -ctk/-ctv q4_0   the whole context; q8_0 K/V runs out of memory at 256K
#  -ub 512 -b 1024            reads prompts about 28% faster than -ub 256 (11K tokens at 606-617 tok/s against 474-482).
#                             It needs kho=off on the kernel's command line (/boot/efi/cmdline.txt): without it the kernel
#                             keeps ~870 MB that the GPU can't use (Kexec HandOver), and long prompts run the
#                             console out of memory. The check below falls back to -ub 256 if that memory isn't free
#  --cache-ram 0              the prompt cache lives in host RAM, the scarce part
#  --ctx-checkpoints 1        Qwen4 is partly recurrent and checkpoints its state in RAM; the default
#                             count of checkpoints ran the console out of memory
#  no API key                 anyone on the LAN can use it
#  sampling                   Qwen's recommended temperature 1.0, top-p 0.95, top-k 20, min-p 0
# Clients turn thinking off per request with "chat_template_kwargs": {"enable_thinking": false}.
cd /root/llm/master
LD_LIBRARY_PATH=/root/llm/master/build/bin
export LD_LIBRARY_PATH
GGML_VK_ALLOW_SYSMEM_FALLBACK=1
# Cap llama.cpp's f16 K/V scratch for flash attention (patches/01). Uncapped it grows with the context
# and never shrinks. Up to ~32K of context prompt reads keep the faster path.
GGML_VK_FA_DEQUANT_KV_MAX_MB=128
export GGML_VK_ALLOW_SYSMEM_FALLBACK GGML_VK_FA_DEQUANT_KV_MAX_MB
# kho=off alone isn't enough after a soft reboot from a kernel without it: that kernel hands its reserve over as CMA pages
BATCH="-ub 256"
if grep -qw kho=off /proc/cmdline && [ "$(awk '$1=="nr_free_cma"{print $2}' /proc/vmstat)" = 0 ]; then BATCH="-ub 512 -b 1024"; fi
echo "run-llama-qwen4.sh: $BATCH"
exec ./build/bin/llama-server \
  -m /root/models/Qwen4-35B-A3B-UD-IQ2_XXS-00001-of-00002.gguf --alias qwen4 \
  -ngl 99 -fit off -lm mmap -lzm on \
  -np 1 -fa on -c 262144 -ctk q4_0 -ctv q4_0 $BATCH --cache-ram 0 --ctx-checkpoints 1 \
  --jinja \
  --host 0.0.0.0 --port 1234 \
  --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0
