# ps5-llama

**A jailbroken PlayStation 5 as an LLM server: Qwen4-35B-A3B at the full 262K context, or
Inkling-2-Mini with vision.** `llama-server` is the API, a small dashboard shows what the console
is doing, and everything else that would take memory from the model is gone.

<p align="center">
  <img src="docs/screenshots/overview.png" alt="The dashboard: temperature, fan, llama.cpp on/off, memory, disks, services and graphs" width="49%">
  <img src="docs/screenshots/inference.png" alt="The Inference tab: live state, request speeds and the layer map" width="49%">
</p>
<p align="center"><sub>The dashboard (<code>llm-dash</code>, port 80).</sub></p>

> [!NOTE]
> **This repo follows one person's PS5.** It documents what runs on that console, and changes when the
> console does: models, defaults and steps can change without notice, and nothing here is guaranteed to
> keep working. For a fixed point, use a tag: [`usb-32gb`](https://github.com/fragtion/ps5-llama/tree/usb-32gb)
> is the last version from when the console ran from a 32 GB USB drive.

> [!WARNING]
> **You do all of this entirely at your own risk and liability.**
>
> - **Jailbreaking.** Running Linux needs a jailbroken PS5. That may void your warranty, breach
>   the console's terms of use, and get the console or your account banned from PlayStation
>   Network. It can also leave the console unusable if something goes wrong. Nothing here is
>   permanent: every reboot drops the jailbreak and needs a manual re-run.
> - **Heat.** LLM inference holds the GPU, memory and CPU at full load for minutes or hours at a
>   time. That is a different kind of load from gaming, and it **may generate more heat than the
>   console was designed to handle**.
>   - Give the console plenty of free air on all sides, and don't enclose it.
>   - Consider extra cooling, such as a desk fan or a cooling stand.
>   - Keep fan control on (`ps5fan.service`, below) and check temperatures under load.
>   - Don't leave it running unattended until you know how hot it gets in your room.
> - **No support.** This is a hobby project, shared as-is. See [Warranty](#warranty).

---

## Contents

- [What you get](#what-you-get)
- [What you need](#what-you-need)
- [How it works](#how-it-works)
- [Part 0: Ubuntu on the PS5, debloated](#part-0-ubuntu-on-the-ps5-debloated)
- [Setup](#setup)
- [Day to day](#day-to-day)
- [Troubleshooting](#troubleshooting)
- [Repository layout](#repository-layout)
- [Credits](#credits)
- [Warranty](#warranty) · [License](#license) · [Coffee](#coffee)

---

## What you get

Pick one model; the console holds one at a time.

| | Qwen4-35B-A3B (default) | Inkling-2-Mini |
|---|---|---|
| Quant, files | unsloth UD-IQ2_XXS (Dynamic 3.5), 23.9 GB | unsloth UD-IQ2_XXS, 8.5 GB + 0.6 GB vision |
| Context | 262,144, text only; or 200,000 with [MTP drafting](#mtp-drafting-is-optional) | 262,144 with vision |
| Generation, short prompt | ~72-77 tok/s; code at 84-92 with drafting | ~44 tok/s |
| Agentic coding (7 repo tasks with hidden tests, 3 runs) | **20/21**, 4.6 min a task (and 7/7 with the current flags) | 18/21, 10.5 min a task |
| Run script | [`run-llama-qwen4.sh`](bin/run-llama-qwen4.sh), with drafting [`run-llama-qwen4-drafting.sh`](bin/run-llama-qwen4-drafting.sh) | [`run-llama-inkling.sh`](bin/run-llama-inkling.sh) |

Qwen4 is the stronger and faster model, so it's the default. Take Inkling when you need images.
Inkling also comes as ISTA-DASLab's GSQ-RCO IQ3_S, the better quant of it (19/21 on the same
tasks, and it passed every check of a small quality set that UD-IQ2_XXS fails), at 128K text only
or 64K with vision: [`run-llama-inkling-iq3s.sh`](bin/run-llama-inkling-iq3s.sh).

### Qwen4-35B-A3B

[Qwen4-35B-A3B](https://huggingface.co/Qwen/Qwen4-35B-A3B) (35B parameters, 3B active per token)
at unsloth's UD-IQ2_XXS quant, at 262,144 tokens of q4_0 KV. Measured on the console, 2026-12-07
(llama.cpp 8387d233a with the two [patches](patches)):

| Prompt | Prompt read | Generation | Recall (4 facts spread through the prompt) |
|---|---|---|---|
| short (rewriting a 190-line file with a rename) | 395 tok/s | 64 tok/s, output exact | — |
| short (new text) | — | 64 tok/s | — |
| 217K tokens | 207 tok/s (17.5 min) | **36 tok/s** | 3/4 |

**Newer builds are faster.** b13412 with the patches rebased (2026-12-17; same flags, same console):

| | 8387d233a | b13412 |
|---|---|---|
| Generation, short prompt | 64.0 tok/s | **69.6 tok/s** |
| Prompt read, 3K tokens | 393 tok/s | 412 tok/s |
| Prompt read, 39K tokens | 310 tok/s | **423 tok/s** |
| Long prompt: read / generation | 207 / 36.7 tok/s (217K) | **362 / 43.7 tok/s** (238K) |
| GPU memory in system RAM, idle | 4,888 MB | 4,740 MB |

The long prompt got 4/4 on b13412, and the lowest free RAM was 252 MB. The 39K recall gave the same
answers on both builds. The first request after a start reads prompts more slowly while the GPU
compiles its shaders.

**b13590** (2026-12-21) has most of patch 02 upstream. Same
flags, generation in tok/s over three runs each, with b13412 run again afterwards as a check:

| | b13412 | b13590 | b13412 again |
|---|---|---|---|
| Code | 67.6 / 71.2 / 71.5 | **68.6 / 72.1 / 72.6** | 67.5 / 71.0 |
| Prose | 66.0 / 68.3 / 68.8 | **67.3 / 69.5 / 70.2** | 66.4 / 68.8 |
| 9.5K-token prompt | 17.4-17.7 s | 17.4-17.7 s | — |

Recall on b13590: 40K tokens read at 481 tok/s, 4/4; 242K tokens read at 402 tok/s, then 48.1 tok/s
generation, 4/4, with at least 448 MB of RAM free throughout. That's a different prompt from the
238K one above, so the two aren't directly comparable.

**Since 2026-12-22 the console runs b13637** (2026-12-22). Its new Vulkan changes (a mat-mul path for
very small K, a density gate for MUL_MAT_VEC_ID, faster short get_rows, FP8 K/V flash attention)
made no measurable difference to Qwen4 here: code 68.5 / 71.9 / 72.1 tok/s against 68.7 / 72.0 and
68.5 / 71.5 on b13590 before and after, prose 66.9-70.2 against 67.5-69.6, the 9.5K-token prompt
537-542 tok/s against 538-544. backend-ops passed every case of the ops Qwen4 uses.

In the 217K recall on 8387d233a, the fourth question asked which file came third in the prompt. Qwen4
named the wrong one, then listed the first three files in the right order. Inkling scored 4/4 on
the same test, but at 21 tok/s.

**Agentic coding** (7 small repo tasks: the model reads, edits and tests the code through tool calls,
then hidden tests check the result):
- **The same flags at `-ub 256`:** 7/7 on 2026-12-07, with no memory trouble. 4.9 min and 14.4K generated
  tokens a task; the deepest context was 49K. One malformed tool call and one failed edit, both
  recovered.
- **The current default** (`-ub 512`, `kho=off`, the 2026-12-28 model file): 7/7 on 2026-12-30, 2.1 min and
  6.9K generated tokens a task, deepest context 31K, at least 155 MB of RAM available.
- **Earlier runs:** at 128K and `-ub 512`, 20/21 over three runs. Inkling UD-IQ2_XXS scored 18/21
  at 10.5 min a task, and Inkling IQ3_S scored 19/21.

- **How 23 GB runs on a 16 GB console:** the second of its two files is a single 11.5 GB per-layer
  embedding table. llama.cpp maps it and reads the rows each token needs from disk (`-lzm on`),
  so it never has to fit in memory. The layers themselves don't fit the 8 GiB VRAM carve-out
  either: `GGML_VK_ALLOW_SYSMEM_FALLBACK=1` lets them spill into GTT, the system RAM the GPU maps,
  and the GPU still does all the math. Experts on the CPU instead run about 5x slower.
- **Text only at 262K:** the vision projector doesn't fit beside 262K. At 128K it does: with a Q8_0
  projector (611 MB), `-c 131072` and `-ub 512` it read every label and value of a generated bar chart
  correctly, and filled its context to 128K with at least 127 MB of RAM available. The F16 projector
  (899 MB) left only 77 MB before any long prompt. For images at 262K, use Inkling.
- **Thinking** is on by default. Per request: `"chat_template_kwargs": {"reasoning_effort": "low"}`
  (`low`, `high` or `xhigh`), or `{"enable_thinking": false}` to turn it off. Other effort names
  are rejected with an HTTP 500 by the chat template.
- **Memory is the tight spot.** Two flags are required:
  - **`-ub 512` only with `kho=off`:** without it the console ran out of memory 45K to 123K tokens into
    a long prompt. The script falls back to `-ub 256` in that case ([why](#khooff-870-mb-more-memory)).
  - **`--ctx-checkpoints 1`:** the default number of recurrent-state checkpoints ran the console
    out of memory too.

#### The model file: unsloth's Dynamic 3.5 build

On 2026-12-28 unsloth replaced UD-IQ2_XXS under the same file name (first shard 12.4 GB, sha256
`ec9685f9…fa80`; it was 11.9 GB). Compared on the console at the default 262K setup:

| | Dynamic 3.5 | The file before |
|---|---|---|
| Code / prose | 70-72 / 66-70 tok/s | 68 / 66 tok/s |
| 32 sums, thinking off | **30** | 16 |
| 7 agent tasks, one round | 7 | 7 |
| 218K-token recall | 404 tok/s, 3/3 | not run |

If you downloaded shard 1 before then, delete it and run [`fetch-models.sh`](bin/fetch-models.sh)
again. Shard 2 is unchanged. The other figures in this section were measured with the earlier file.

#### `kho=off`: 870 MB more memory

ps5-linux's 7.3.3 kernel sets aside about 870 MB at boot for Kexec HandOver. Those pages count as free, but the
GPU can't use them, so long prompts ran out of memory with RAM apparently to spare. `kho=off` on the
kernel's command line ([Setup](#setup), step 2) gives them back, and that pays for bigger prompt
batches. Measured 2026-12-30 on b13637 with the 2026-12-28 file, both columns with `kho=off`:

| 262K, no drafting | `-ub 256` | **`-ub 512 -b 1024` (default)** |
|---|---|---|
| Code | 76-77 tok/s | 73-77 tok/s |
| Prose | 72-73 tok/s | 72-73 tok/s |
| 11K-token prompt | 474-482 tok/s | **606-617 tok/s** |
| 238K-token prompt: read / generation | not run | **477 / 58 tok/s**, 4/4 facts |
| Three more turns, up to 256,935 tokens | not run | 56-59 tok/s |

- **It's tight at the very end.** The lowest available RAM was 331 MB on short prompts and 77 MB with the
  context 98% full, on top of the 128 MB the kernel keeps for itself. For more room, use `-ub 256`
  (about 165 MB more).
- **`-ub 1024` doesn't fit at 262K:** it read 11K tokens at 726-750 tok/s, but ran short of memory
  partway through the 238K prompt.
- [`run-llama-qwen4.sh`](bin/run-llama-qwen4.sh) checks at every start that the memory really is free, and falls back to
  `-ub 256` if it isn't.
- **From 7.3.8 on it's the default:** that kernel sets nothing aside unless you ask for it. The option does no
  harm there, and [`ps5-kernel`](#4-kernel-updates-without-reflashing) installs 7.3.8.
- **One soft reboot isn't enough the first time.** A 7.3.3 kernel booted without `kho=off` hands its reserve
  to the next one. After adding the option, power-cycle or soft reboot twice. `grep nr_free_cma
  /proc/vmstat` shows 0 when it worked.
- **It works from the jailbreak loader too,** not only over soft reboots (2026-12-31). If yours doesn't
  boot with it, take the option off the line in `cmdline.txt` again.

#### MTP drafting is optional

Qwen4 has a multi-token-prediction (MTP) layer that can draft the next tokens for the main model to
check. It speeds up code and coding agents, and it slows down free-form writing. It needs a smaller
context, because it loads about 475 MB of extra weights plus its own K/V. Measured 2026-12-30 at the default temperature 1.0:

| | **No drafting, 262K (default)** | 2 drafts, 160K |
|---|---|---|
| Code | 73-77 tok/s | **84-92 tok/s** |
| Thinking | 72-74 tok/s | 67-84 tok/s, 75 on average |
| Explanations | 73-74 tok/s | 69-74 tok/s |
| Stories | **72-73 tok/s** | 57-62 tok/s |
| 11K-token prompt | **606-617 tok/s** | 549-556 tok/s |
| Coding turns, 45-58K deep | 69 tok/s | **85-92 tok/s** |
| Coding turns near the end of the context | 56-59 tok/s (257K) | 68-82 tok/s (161K) |
| Lowest available RAM | 77 MB (257K) | 119 MB (161K) |
| 7 agent tasks: generation | 70.1 tok/s | **82.6 tok/s** (79% of drafts accepted) |
| 7 agent tasks: passed, one round | 7 | 6; the failed one then passed twice |

The table's drafting column is the faster-reading 160K setup (`-c 163840 -ub 512 -b 1024`); its short-prompt
speeds were taken at 128K, and writing was within 1-2% at 196K.

**`llm-mode qwen4-drafting` runs 200K.** It trades prompt speed for context: `-c 200000 -ub 256 -b 512`, plus a
smaller kernel memory reserve and more use of zram, which
[`run-llama-qwen4-drafting.sh`](bin/run-llama-qwen4-drafting.sh) sets when it starts and `run-llama.sh` undoes
when you switch away (`llm-mode qwen4`). It needs `kho=off`; without it the script starts the default setup.
Filled to 198K tokens (2026-12-30):

| 2 drafts at 200K | |
|---|---|
| 180K-token prompt | 364 tok/s, 4/4 facts found |
| Coding turns, 186-198K deep | 75-82 tok/s |
| Code, short prompt (one run) | 80 tok/s |
| Lowest available RAM | 223 MB, with 48 MB kept for the kernel instead of 128 |

For faster prompts at 160K, change those three flags and delete the script's `sysctl` lines. The idea of 200K
drafting comes from [wadsmi's fork](https://github.com/wadsmi/ps5-llama), which runs it with unsloth's earlier,
496 MB smaller model file. That fits too, at `-ub 512` and with the normal reserve (lowest 222 MB), but the
earlier file is less accurate ([comparison](#the-model-file-unsloths-dynamic-35-build)). The drafting flags:

```
--spec-type draft-mtp --spec-draft-n-max 2 --spec-draft-sampling probabilistic -ctkd q4_0 -ctvd q4_0 --spec-draft-n-ubatch 64
```

- **Rejected drafts are what slow it down.** Drafts were accepted 82% of the time on code, 63% on
  thinking, 59% on explanations and 39% on stories, and a step with 2 drafts takes about twice as long as
  a plain token. Free memory makes no difference to speed: 128K and 262K wrote within 4% of each other.
- **`--spec-draft-sampling probabilistic` matters at temperature 1.0.** The default greedy drafts wrote
  thinking at 69 tok/s instead of 75; everything else was within 4%.
- **Above 160K the smaller reserve is what makes it fit.** With the normal one, 196K ran short of memory at both
  `-ub 256` and `-ub 512`, at or on the way to 172K tokens. 262K needs `GGML_VK_FA_DEQUANT_KV_MAX_MB=32` on
  top of the 200K settings. That leaves 36 MB and reads prompts at 420-430 tok/s, and without those
  settings a 43K-token prompt hung the console for 28 minutes. Don't use it.
- **What didn't help:**
  - 1 draft: code 84 and stories 66 tok/s on average, thinking the same. A milder version of the same trade.
  - 3 drafts: code 92, thinking 69, stories 51 tok/s.
  - `--spec-draft-p-min 0.4`: code 87, thinking 61, stories 49 tok/s.
  - `--spec-type ngram-map-k` (no MTP, 2026-12-22): code 50-65 tok/s, slower than no drafting.
- **It can't be switched per request:** this llama.cpp build ignores `speculative.n_max` in a request.
- **The model file must have Qwen's updated MTP layer.** On 2026-12-07 Qwen updated `blk.40`, and
  unsloth re-uploaded every first shard with it (sha256 `a3279790…cc3b`, was `514843cf…a295`). The
  2026-12-28 file has it too.
  [`fetch-models.sh`](bin/fetch-models.sh) checks for the new one. If your shard 1 was downloaded
  before then, delete it and run `fetch-models.sh` again. Shard 2 is unchanged, and without drafting
  the two files behave the same.
- **Earlier tests** (2026-12-22, 196K, the earlier model file, temperature 0.7): 2 drafts gave code 87-98
  and explanations 68-72 tok/s against 68-72 and 67-70 without.

#### Strata: being evaluated, help welcome

[Strata](https://github.com/Niko1221/Strata) is another engine that runs Qwen4 from disk. **We're actively testing it on this
console, and contributions are welcome:** patches, settings and results from your own PS5, as a pull request or an issue.

So far we've built 0.2.35 with
[strata-ps5](https://github.com/muller-camille/strata-ps5)'s patch and ROCm, and tested it on 2027-01-01 from the
[M.2 SSD](#5-optional-linux-on-an-m2-ssd), on kernel 7.3.8 with a 262K context and 3 drafts:

| | llama.cpp 262K (default) | llama.cpp drafting, 200K | Strata, UD-IQ2_XXS¹ | Strata, GSQ IQ3_XXS | Strata, GSQ Q3_K² |
|---|---|---|---|---|---|
| Code | 77 tok/s | **94 tok/s** | 83 tok/s | 65 tok/s | 48 tok/s |
| Prose | **77 tok/s** | 64 tok/s | 66 tok/s | 59 tok/s | 48 tok/s |
| 238K-token prompt: read | 474-476 tok/s | – | **673 tok/s** | 669 tok/s | 631 tok/s |
| Generation after it | **57-58 tok/s** | – | 28-45 tok/s | 18-32 tok/s | 11-23 tok/s |
| 7 agent tasks, two rounds | 13/14 in 37 min | 14/14 in 31 min | **14/14 in 28 min** | 14/14 in 78 min | 13/14 in 38 min |
| 32 sums, no thinking³ | **31/32** | – | 16/32 | 27/32 | 30/32 |

¹ The file from before 2026-12-28; the [Dynamic 3.5 build](#the-model-file-unsloths-dynamic-35-build) llama.cpp runs here doesn't load in Strata.\
² Needs `--prefill 2048` for long prompts: at 4,096 it ran out of graphics memory on the 238K one. The agent tasks and sums ran at 4,096.\
³ Like "What is 23 x 31 + 245?", answered straight away. With thinking on, all four models we tried it on got 32/32.

It reads long prompts 30-40% faster, then writes more slowly after them, and it needs about 8.5 GB for ROCm on top of its own
copy of each model. The drive, at about 2 GB/s, looks like what holds it back; we haven't tried a faster one. It also crashed
until we set `amdgpu.no_system_mem_limit=1`.

What it adds is room for larger quants, which llama.cpp can't hold on this console. Q3_K runs at the full 262K, and two
4-bit builds (UD-IQ4_XS and GSQ Q4_K_S) ran at 28 tok/s for code and 37 for prose in a short check. In these small tests,
though, Q3_K did no better than the default 2-bit build, so llama.cpp stays the default here, and `llm-mode qwen4-drafting` is our
pick for coding. Harder tests that separate the quants would be a good contribution.

**Setting it up:** [StrataPool](https://github.com/fragtion/StrataPool), our Strata fork, now carries the PS5 patch on a newer engine.
Its [PS5 guide](https://github.com/fragtion/StrataPool/blob/main/docs/PS5.md) has the build command and the settings. It also covers
sharing a model too big for the console between a PS5 and a PC: Qwen3.8-Flash-Next Coder (IQ1_M, 262K context) wrote code at
40-48 tok/s with a PC that has an RTX 3060. The table above is from the older 0.2.35 build.

### Inkling-2-Mini with vision

[Inkling-2-Mini](https://huggingface.co/thinkingmachines/Inkling-2-Mini) (26.4B parameters, 3.4B
active per token, natively multimodal) at unsloth's UD-IQ2_XXS quant (8.5 GB), with its F16 vision
projector, at 262,144 tokens of q4_0 KV. Measured on the console, 2026-11-23:

| Prompt | Prompt read | Generation | Recall (4 facts spread through the prompt) |
|---|---|---|---|
| short | 118–142 tok/s | 34–35 tok/s | — |
| 123K tokens | 141 tok/s | 19.5 tok/s | 4/4 |
| 241K tokens | 96 tok/s | 13.7 tok/s | 4/4 |
| 259K tokens (99% of the context) | 91 tok/s | 13.2 tok/s | 4/4 |

- **Newer builds are faster at depth:** on 2026-12-03 (llama.cpp ff37ac728, Mesa 26.3.1, kernel
  build 768f934) a 244K-token recall got 4/4 at 100 tok/s prompt read and **21.4 tok/s**
  generation (13.4 on the previous build). llama-bench: generation 44.4 tok/s (was 42.5), and
  38.6 at 32K of context (was 32.8).
- **Faster edits (n-gram drafting):** `--spec-type ngram-mod` guesses the next tokens from text
  already in the conversation and checks them in one batch; the model still decides every token,
  so quality is unchanged. Rewriting a 190-line Python file with a rename ran at 59 tok/s instead of ~35, with 87%
  of the guesses accepted; new text runs at the usual speed. A 245K-token recall with it on still
  got 4/4 (94 tok/s prompt read, 13.6 tok/s generation), and it uses no extra memory.
- **Vision:** a generated bar chart was read correctly in full (title, each bar's value and colour,
  the tallest bar, a ticket code) in 6 s; the image itself was encoded in 0.7 s.
- **Long prompts take a while:** the 259K-token prompt took 47 minutes to read. Later turns of the
  same conversation reuse the cache and only read what's new.
- **Memory:** with vision at 262K and `-ub 512`, ~1 GB of RAM is free after loading; the 259K
  prompt then used ~600 MB of it.
- **Quality checks:** a coding task (merging intervals) passed its tests, a C++ bug hunt found every
  bug, and tool calls work. A harder coding task at `reasoning_effort: medium` spent its whole
  6,000-token budget thinking, so give hard tasks room.

**llama.cpp, two patches** ([`patches/`](patches)), on release b13637 (2026-12-22); see
[`build-llama.sh`](bin/build-llama.sh):

- **01, ours:** caps a flash-attention scratch buffer that otherwise grows with the context.
- **02, an upstream Vulkan PR that isn't merged yet:** #33488 gives every thread of the quantized
  mat-vec shader the same loop count. The rest of the earlier patch is upstream now: the fused MoE
  expert kernels (#33745, merged 12-19), the topk_moe expert selection (#33170) and the fusion of
  Qwen4's sigmoid gate (#33710). #33287 and #33286 were closed in favour of upstream's Vulkan
  codegen, which b13590 and later have.

Inkling needs nothing extra any more. Its attention adds a relative-position bias; without a GPU
kernel for it, llama.cpp materialises that bias, which costs a 3.4 GB compute buffer at 32K and
rules out 262K. PR #32740 computes it inside flash attention instead (242 MB at 32K on Vulkan), and
upstream now has all of it, Vulkan kernel and q4_0/q8_0 KV included (#32740, #33053, #32898,
#33178).

## What you need

- **A PS5 that can be jailbroken.** This guide was written on firmware **13.60**, and the loader
  it uses is built for exactly that firmware ([Part 0](#0-boot-linux)). Don't update a console you
  want to use for this: newer firmware can close the exploit.
- **A USB SSD or drive** for Ubuntu and the model: 32 GB at minimum. That holds Qwen4 with ~1.5 GB
  to spare, or Inkling with room left over; 64 GB or more holds every model here (see [disk space](#disk-space)).
- **Optional: an M.2 NVMe SSD** in the console's slot. Models load about twice as fast and Qwen4 writes
  slightly faster, but nothing here needs one ([what it gains](#5-optional-linux-on-an-m2-ssd)).
- **A PC on the same LAN** to host the jailbreak page, flash the drive and SSH in.
- **Cooling.** Read the [warning](#ps5-llama) above.

## How it works

```
   clients (OpenAI API, no key)                browser
                 |                                 |
       <console>:1234  llama-server        <console>:80  llm-dash
         Qwen4-35B-A3B, 262K q4_0 KV (or Inkling-2-Mini + vision projector)
```

- **Memory.** Linux on a PS5 sees ~7 GB of ordinary RAM, plus the GPU's memory: an 8 GiB VRAM
  carve-out and GTT, from the same 16 GB pool. The model's layers and its KV cache sit in GPU
  memory. Inkling reads nothing from disk at inference time. Qwen4 reads rows of its per-layer
  embedding table from disk as it goes, so its model files belong on the console's own drive, not
  on a network share.
- **Why 262K fits.** Inkling: only 8 of its layers keep a full-length KV cache; the rest use a
  1,024-token sliding window. Qwen4: 30 of its 41 layers are recurrent, with a fixed-size state
  instead of a KV cache.

---

## Part 0: Ubuntu on the PS5, debloated

### 0. Boot Linux

We used the [ps5-linux](https://github.com/ps5-linux) project's **Ubuntu 26.04 image**
(`ps5-ubuntu2604.img.xz` from [ps5-linux-image releases](https://github.com/ps5-linux/ps5-linux-image/releases);
kernel 7.1.7). The loader payload came from the **soniciso1 fork**
([soniciso1/ps5-linux-loader, release v13.60](https://github.com/soniciso1/ps5-linux-loader/releases/tag/v13.60);
205,592 bytes, md5 `0ea76658376b0743ba4f28a390bfe4e0`).

> [!NOTE]
> **Which loader?** On firmware 13.60, the upstream loader we tried (v2.5) died with
> `SIGILL / privileged instruction fault` in its GPU-arm path. The soniciso1 13.60 build armed
> correctly and boots Linux: the log shows `Retail console detected` and
> `Finished preparation. Going to rest mode in 5 seconds.` If your firmware differs, check the
> ps5-linux project and its forks for a loader that matches it.

**Console settings, once:**
1. `Settings → System → Power Saving → Features Available in Rest Mode → Supply Power to USB Ports`:
   **Always**.
2. `Settings → HDMI → Enable HDMI Device Link`: **off**.
3. Plug the drive into the **front-bottom USB-C port** or a **rear USB-A port**, not the
   front-top USB 2.0 port.

**Flash the drive:**
1. Write the image with [balenaEtcher](https://etcher.balena.io/) (or `dd`).
2. Before the first boot, edit two files on the image's FAT boot partition:
   - `vram.txt`: `0x200000000` (an 8 GiB VRAM carve-out). The valid sizes are 256 MB up to 12 GB.
   - `cmdline.txt`: append `ttm.pages_limit=4063232`. That is 15.5 GiB of GTT in 4 KiB pages; the
     default cap is lower, and the GPU reads GTT as fast as the carve-out. Also append `kho=off`,
     which frees [about 870 MB](#khooff-870-mb-more-memory) on kernel 7.3.3.

   A complete line looks like this:

   ```
   root=LABEL=ubuntu2604 rw rootwait console=ttyTitania0 console=tty0 video=DP-1:1920x1080@60 mitigations=off idle=halt preempt=full ttm.pages_limit=4063232 kho=off
   ```

**Every boot:**
1. **Power-cycle the console** (a full shutdown, not rest mode).
2. Run your jailbreak in the console's browser until an ELF loader listens on port 9021.
3. Send **only** the loader ELF: `nc <console-ip> 9021 < ps5-linux-loader.elf` or similar.
   - Don't load anything else in that session (kstuff, etaHEN, ShadowMountPlus, an FTP server…).
     A session with other payloads loaded makes the loader freeze instead of suspending.
4. The LED blinks orange, then turns **steady orange**. Press the power button. A **white LED**
   means Linux is booting.

### 1. First boot

```bash
# the console boots the ps5-linux kernel from the boot partition: don't let apt replace it
apt-mark hold linux-ps5 linux-generic linux-image-generic linux-headers-generic \
  linux-generic-hwe-26.04 linux-image-generic-hwe-26.04 linux-headers-generic-hwe-26.04

# newer Mesa (RADV) than Ubuntu ships
add-apt-repository ppa:kisak/kisak-mesa && apt update && apt -y upgrade

# fan control and boost clocks (CPU 3.5 GHz, GPU 2.23 GHz): always run the fan with boost
# plus what Setup needs to build llama.cpp: compiler, cmake, Vulkan headers and loader, the GLSL compiler, Vulkan driver
apt install -y zlib1g-dev git build-essential cmake libvulkan-dev glslc spirv-headers \
  mesa-vulkan-drivers vulkan-tools
git clone https://github.com/ps5-linux/ps5-linux-tools /root/ps5-linux-tools
cd /root/ps5-linux-tools && make && ./install.sh   # installs and enables ps5fan + ps5boost
```

Set up SSH (`apt install openssh-server`) and work from your PC from here on.

### 2. Debloat

The image is a full Ubuntu desktop. On a console with ~7 GB of RAM, every MB the desktop holds
is a MB the model doesn't get. On a 32 GB drive the disk space matters just as much. These are the exact
commands we ran, in this order.

```bash
# office suite, CJK/emoji fonts, input methods
apt purge -y libreoffice libreoffice-core libreoffice-common libreoffice-writer libreoffice-calc \
  libreoffice-impress libreoffice-math libreoffice-style-yaru libreoffice-gnome libreoffice-help-en-us fonts-opensymbol
apt purge -y fonts-noto-cjk fonts-noto-color-emoji ibus ibus-data ibus-libpinyin ibus-gtk3 ibus-gtk4

# snapd. This also removes firefox (a snap), ubuntu-desktop, gdm3 and gnome-shell: the whole
# graphical desktop goes with it.
apt purge -y snapd gir1.2-snapd-2 ubuntu-wallpapers-resolute

# speech, firmware for hardware the PS5 doesn't have, the boot splash, desktop apps, power daemons
apt purge -y speech-dispatcher espeak-ng espeak-ng-data python3-pyaudio python-babel-localedata
apt purge -y firmware-sof-signed linux-firmware-nvidia-graphics linux-firmware-intel-wireless \
  linux-firmware-qualcomm-misc linux-firmware-qualcomm-wireless linux-firmware-mellanox-spectrum linux-firmware-marvell-prestera
apt purge -y plymouth gnome-calculator gnome-calendar gnome-characters gnome-clocks gnome-font-viewer \
  gnome-logs gnome-disk-utility gnome-initial-setup gnome-online-accounts gnome-remote-desktop
apt purge -y power-profiles-daemon switcheroo-control rtkit
apt purge -y fwupd fwupd-signed modemmanager restic aspell aspell-en cracklib-runtime

# audio and printing (optional: frees disk space, nothing of it runs without a desktop)
apt purge -y pipewire-audio wireplumber pulseaudio cups-daemon legacy-printer-app libpappl-retrofit1 libpappl1t64

# everything the above left orphaned (several hundred packages)
apt autoremove --purge -y

# autoremove takes firmware the PS5 *does* need: put it back
apt install -y linux-firmware-mediatek linux-firmware-amd-graphics

# boot to a console, not a display manager
systemctl set-default multi-user.target
```

> [!IMPORTANT]
> **Don't skip the firmware line.** `linux-firmware-amd-graphics` is the GPU's firmware.
> `linux-firmware-mediatek` covers the MediaTek Bluetooth chip (`btmtk`). The NXP Wi-Fi firmware
> is staged separately by the image's `ps5-stage-firmware.service`. Reinstall both packages
> **before** you reboot.

Reboot (re-jailbreak) and check `free -m`: the desktop's memory is now free for the model.

### 3. Memory and network tuning

The files are in [`system/`](system). Copy them on the console:

```bash
cp system/sysctl.d/*.conf /etc/sysctl.d/          # min_free_kbytes, BBR, ARP (see the comments)
cp system/modules-load.d/bbr.conf /etc/modules-load.d/
cp system/zram-generator.conf /etc/systemd/       # compressed swap, half of RAM, zstd
mkdir -p /root/bin && cp bin/ps5-fan bin/ps5-kernel /root/bin/   # see Temperatures and step 4
mkdir -p /etc/systemd/system/ps5-stage-firmware.service.d   # boot ordering fix, see below
cp system/systemd/ps5-stage-firmware.service.d/ordering.conf /etc/systemd/system/ps5-stage-firmware.service.d/
mkdir -p /etc/systemd/system/ps5fan.service.d   # ps5_control --fan only on kernel 7.1, see Temperatures
cp system/systemd/ps5fan.service.d/kernel-7.1-only.conf /etc/systemd/system/ps5fan.service.d/
systemctl daemon-reload
modprobe tcp_bbr && sysctl --system
cp system/systemd/ps5-fan-target.service /etc/systemd/system/   # quieter fan on kernel 7.3, optional: see Temperatures
systemctl enable --now ps5-fan-target
```

- **`90-llm-memory.conf`** keeps 128 MiB free for the kernel, networking and sshd when GPU
  allocations fill RAM.
- **`91-llm-net.conf`**: BBR + fq, and no slow start after idle. The PS5's NIC drops packets
  on receive. Cubic halves its window at every drop; BBR doesn't. It roughly doubles LAN
  throughput, which shows when copying model files to the console.
- **`92-llm-arp.conf`**: only needed if a console has ethernet *and* Wi-Fi in the same subnet.
  See [ARP flux](#two-nics-in-one-subnet-arp-flux).
- **`oom.conf`** is a systemd drop-in for the llama-server unit ([Setup](#setup), step 3). Pinned GPU memory can't be
  swapped, so running out makes the kernel thrash for minutes instead of killing anything. This
  has systemd-oomd kill the model server first instead.
- **`ps5-stage-firmware.service.d/ordering.conf`** makes the files above apply at boot. Without
  it they may not. The image's `ps5-stage-firmware.service` (Wi-Fi firmware, from the `linux-ps5`
  package) runs before `systemd-modules-load` but, as a normal service, after `sysinit.target`,
  and that's an ordering cycle. To break it, systemd drops the start jobs for
  `systemd-modules-load`, and on some boots also `systemd-sysctl` and `apparmor` (it varies), so
  `/etc/sysctl.d` and `/etc/modules-load.d` aren't applied and no AppArmor profiles are loaded.
  The `sysctl --system` above hides this until the next reboot. The drop-in turns it into an
  early-boot unit. Upstream fixed it on 2026-11-08
  ([ps5-linux-image#49](https://github.com/ps5-linux/ps5-linux-image/pull/49)). Images built
  before then, such as `linux-ps5` 7.1.7, still need the drop-in. On a fixed image, and with
  the `linux-ps5` 7.3.3 package or later (step 4), which ships the fixed unit, it changes nothing. To check, `systemd-analyze verify multi-user.target` should print no
  "ordering cycle" lines. After a reboot, `journalctl -b | grep "ordering cycle"` should be
  empty and `systemctl is-active systemd-sysctl apparmor` should print `active` twice.
  `systemd-modules-load` may then show `failed`. That's because cups-filters'
  `/etc/modules-load.d/cups-filters.conf` lists `lp` and `ppdev`, which the PS5 kernel doesn't
  have. It's harmless: the remaining modules, `tcp_bbr` among them, still load.

### 4. Kernel updates, without reflashing

ps5-linux publishes each kernel as a `linux-ps5` deb on the
[ps5-linux-patches releases](https://github.com/ps5-linux/ps5-linux-patches/releases), so a new
kernel doesn't need a new image. [`ps5-kernel`](bin/ps5-kernel) installs one pinned
release, currently **7.3.8** (`kernel-7.3.8-4a985ce`; the script checks the deb's SHA-256), in
place of the running one. ps5-linux also rebuilds a version with new patches; `ps5-kernel` records
which build it installed, so a newer build of the running version installs in place:

```bash
ps5-kernel install    # install 7.3.8; the next jailbreak boots it
ps5-kernel try        # soft reboot (kexec) into it now: no jailbreak needed
ps5-kernel            # running kernel, package, what the next jailbreak boots
```

Needs 600 MB free on `/`. **If the console has an M.2 SSD, use `ps5-kernel` for every kernel update:** a plain
package install builds an initrd that can't find Linux on a normally partitioned one ([why](#5-optional-linux-on-an-m2-ssd)).

Kernels only move forward: never soft reboot into an older kernel. Its
Wi-Fi driver may not take over the IW620 chip a newer kernel left running, and then
`wpa_supplicant` hangs holding the kernel's network lock, with NetworkManager and every new SSH
session stuck behind it until a power cycle.

Why not just `dpkg -i`:

- The postinst takes the most recently changed directory in `/lib/modules` as the new kernel,
  but dpkg deletes the old kernel's files after unpacking the new ones. `ps5-kernel` unpacks,
  marks the new directory, and only then configures.
- The image holds `linux-ps5`. `ps5-kernel` installs anyway, then holds it again.
- With an M.2 SSD in the console, `ps5-kernel` first adds the step that finds its partitions to
  `/etc/initramfs-tools`, and checks afterwards that the new initrd has it.

What 7.3.8 changed, tested on 2027-01-01 with llama.cpp b13637:

- **Speed:** the same as 7.3.3. Qwen4 at 262K wrote 77 tok/s on all four kinds of text and read an 11K-token prompt at 613-622
  tok/s; drafting at 200K wrote code / prose / explanations / reasoning at 94 / 64 / 78 / 80 tok/s.
- **Long contexts still fit:** both setups found 4/4 facts with the context nearly full, with at least 109 MB (262K) and 295 MB
  (drafting) of RAM available.
- **Memory:** the Kexec HandOver reserve is [off by default](#khooff-870-mb-more-memory).
- **Also new,** from the release's patches: the GPU can be reset after a hang, GPU clock gating and tickless idle save power, and
  kexec was reworked. We've had no hang to test the reset on.
- **Starting it:** it boots from the jailbreak loader, and a soft reboot from 7.3.3 into it took 34 s.
- **How we installed it:** we copied the release's kernel and an initrd built with the same M.2 step to the boot drive by hand.
  `ps5-kernel install` has since put the package on the console too, and built the same initrd, but we kept our
  boot drive's files, so the console hasn't started from ones it wrote.

What 7.3.3 changed, tested on 2026-11-15 with an earlier Qwen3.8-27B setup:

- **Speed:** the same as 7.1.7 with the same build: pp512 158.9 vs 158.6 t/s, pp4096 152.2
  vs 152.2, tg128 21.26 vs 21.24, and llama-server with MTP 24.1 vs 24.1 t/s. Greedy output was
  identical.
- **Fan:** the kernel drives the fan itself, from a curve. `ps5-fan` and the dashboard handle
  both kernels (see [Temperatures](#temperatures)).
- **GPU clock:** leave the `ps5-gpufreq` devfreq device (500-2230 MHz) on its default governor,
  `simple_ondemand`. With the whole model on the GPU it is as fast as `performance`: code 77.5 vs 78.1 tok/s,
  with drafting 94-96 either way, prompts within 1%. Idle, with the model loaded, it drops to 500 MHz:
  the chip went from 59 to 49 °C and the fan from 29% to 10%. `performance` only pays off when
  the GPU waits between short bursts, as with a model split over two machines (9.5 vs 16.8 tok/s in one test).
  If you installed our earlier `90-ps5-gpufreq.rules`, delete it from `/etc/udev/rules.d/` and reboot.
  The GPU throttles from 85 °C on (`ps5_gpufreq.temp_limit`, 50-95), which the benchmarks didn't
  reach (about 72 °C). GPU load, temperature and clock also show up in the amdgpu hwmon.
- **GPU memory:** VRAM is the same 8 GiB. GTT, the system RAM the GPU can map, is now capped
  at the console's RAM (6.7 GiB) instead of `ttm.pages_limit`'s 15.5 GiB, so Vulkan reports
  15 GiB in all instead of 24. The same models and context sizes load as before.
- **Clock:** the RTC driver reads the time from the console's counter plus a correction Sony
  keeps in NVS, and saves a new correction once NTP has synced. Both 7.3.3 boots
  started 49 minutes fast and saved the same −2972 s correction. The jailbreak in between seems
  to have put Sony's value back. `ps5_rtc.write=0` in `/boot/efi/cmdline.txt` stops the writes.
  The clock is then wrong until NTP, as on 7.1.7. 7.1.7 ignores the option.
- **Fixes:** GPU hangs, panics and power-off; per-queue GPU reset without falling back to a full
  reset (which the PS5 can't do before 7.3.8).
- **Boot ordering:** the package's `ps5-stage-firmware.service` has the fix from step 3.

### 5. Optional: Linux on an M.2 SSD

Our console has run from an M.2 SSD since 2026-12-31. **It isn't worth buying one for speed alone.**
Measured on 2027-01-01 with llama.cpp b13637 and a PCIe 3.0 drive (Kingston A2000):

| | USB SSD | M.2 NVMe |
|---|---|---|
| Loading Qwen4, 262K / drafting | 55-58 s / 60 s | **22 s / 27 s** |
| Qwen4 262K: code / prose / explanations / reasoning | 75 / 73 / 74 / 73 tok/s | 74 / 77 / 77 / 77 tok/s |
| Qwen4 drafting: code / prose / explanations / reasoning | 90 / 59 / 73 / 75 tok/s (196K) | 94 / 64 / 78 / 79 tok/s (200K) |
| Qwen4 262K, 238-257K tokens in: read / generation | 477 / 56-59 tok/s | 476 / 59-60 tok/s |
| Loading Inkling, UD-IQ2_XXS / IQ3_S | 46 s / 61 s (SATA SSD over USB) | 25-33 s / 26 s |
| Inkling, generation | ~44 tok/s | ~45 tok/s |

Both columns are on kernel 7.3.3; 7.3.8 is as fast. Reading a prompt is limited by the GPU, so the drive doesn't change it.

- **To install,** follow "M.2 installation" in the
  [ps5-linux-loader README](https://github.com/ps5-linux/ps5-linux-loader#readme). **It erases the M.2,**
  which then can't hold PS5 games. Ours was set up differently, so we haven't tested those steps.
- **The kernel misses an ordinary partition table on the M.2.** It looks where the PS5's own OS keeps
  one. Ours has a normal GPT, so its initrd runs `partx -a /dev/nvme0n1` before it looks for the root partition; without that, the
  same kernel never found it in a virtual machine. `ps5-kernel install` adds this step whenever it sees an M.2 SSD.
- **The USB drive stays.** The console still boots from its FAT partition (`bzImage`, `initrd.img`,
  `cmdline.txt`, `vram.txt`); only `root=` in `cmdline.txt` changes.
- **Connect only one drive with a partition labelled `boot`.** `/boot/efi` mounts by that label, so with an old
  USB drive still attached, a kernel update or a `cmdline.txt` edit can land on the wrong one. Check with
  `findmnt /boot/efi` and `blkid -t LABEL=boot` before `ps5-kernel install`.
- **Check the USB stick.** One of ours returned different data on every read without reporting an error.
  Keep an image of a stick that boots.

---

## Setup

After Part 0, everything lives under `/root`.

1. **Build llama.cpp** with the patches (Vulkan):

   ```bash
   git clone https://github.com/fragtion/ps5-llama /root/ps5-llama && cd /root/ps5-llama
   mkdir -p /root/bin && cp bin/* /root/bin/
   /root/bin/build-llama.sh
   cd /root/llm/master && LD_LIBRARY_PATH=build/bin build/bin/test-backend-ops -b Vulkan0 -o FLASH_ATTN_EXT
   # flash attention on this GPU, Inkling's bias included: ends with "2/2 backends passed"
   # the same with -o MUL_MAT_ID and -o TOPK_MOE checks the MoE kernels from patch 02
   ```
2. **Fetch a model** (checksummed). `MODEL` picks which; the run script must match it (step 3):

   ```bash
   /root/bin/fetch-models.sh                        # Qwen4-35B-A3B, 23.9 GB
   MODEL=inkling /root/bin/fetch-models.sh          # Inkling-2-Mini + vision projector, 9.1 GB
   MODEL=inkling-iq3s /root/bin/fetch-models.sh     # Inkling-2-Mini GSQ-RCO IQ3_S, 11.4 GB
   ```

   Keep Qwen4 on the drive Linux runs from: it reads from its second file while it generates.
   Inkling can live on a second drive: run `MODELS=/mnt/ssd/models /root/bin/fetch-models.sh`,
   then symlink the files into `/root/models`. An NTFS SSD mounts with the kernel's `ntfs3` driver:
   `UUID=<uuid> /mnt/ssd ntfs3 ro,noatime,uid=0,gid=0,nofail,x-systemd.device-timeout=10s 0 0`.
   Read-only (`ro`) is deliberate: loading needs no more, and a power cut can't leave the drive in a
   state `ntfs3` then refuses to mount. To add files, `mount -o remount,rw /mnt/ssd`, and `ro` again after.
3. **Install the service and start it.** It runs Qwen4 until you pick another mode with `llm-mode`
   (see [Day to day](#day-to-day)). It starts at boot from then on, and loading takes about a minute from USB.

   ```bash
   cp system/systemd/llama-server.service /etc/systemd/system/
   mkdir -p /etc/systemd/system/llama-server.service.d && cp system/systemd/oom.conf /etc/systemd/system/llama-server.service.d/
   systemctl daemon-reload && systemctl enable --now llama-server
   ```

   The OpenAI-compatible API is then at `http://<console>:1234/v1`, with `qwen4` (or
   `inkling-2-mini`) as the model name and no API key: anyone on the LAN can use it. With Inkling,
   images go in as `image_url` parts, as with any OpenAI vision model. llama.cpp's web UI is at
   `http://<console>:1234`.
4. **Install the dashboard.**

   ```bash
   cp dash/llm-dash.py dash/llm-dash.html /root/bin/
   cp dash/llm-dash.service /etc/systemd/system/
   echo "LLM_DASH_KEY=$(openssl rand -hex 16)" > /etc/default/llm-dash && chmod 600 /etc/default/llm-dash
   systemctl daemon-reload && systemctl enable --now llm-dash      # http://<console>/
   ```

   Its buttons (fan, llama.cpp on/off) ask once for that key.

The run scripts hold the model flags, each explained there.

## Day to day

```bash
llm-mode on|off|status|list             # start / stop llama-server; list: the modes and which have their model
llm-mode qwen4                          # Qwen4, 262K (the default)
llm-mode qwen4-drafting                 # Qwen4 with MTP drafting, 200K: faster code and agent work
llm-mode inkling                        # Inkling with vision, 262K (inkling-iq3s: the better quant, 128K, text only)
tail -f /root/logs/llama-server.log     # every request's prompt and generation speed
ps5-fan                                 # temperature and fan (see Temperatures)
```

- **Reasoning effort** is set per request with `"chat_template_kwargs": {"reasoning_effort": "low"}`.
  The levels differ by model:
  - **Qwen4:** `low`, `high` and `xhigh`; `{"enable_thinking": false}` turns thinking off. Any
    other name makes the chat template fail with an HTTP 500.
  - **Inkling:** `none`, `minimal`, `low`, `medium`, `high` and `max`; without one the template
    thinks at `high`.
- **Switching models:** `llm-mode <mode>`, or the dashboard's buttons. The model reloads, which cuts off
  requests that are running; the mode stays after a reboot. Each mode is a `run-llama-<mode>.sh` and
  answers under its own model name (`qwen4`, `qwen4-drafting`, `inkling-2-mini`, `inkling-2-mini-iq3s`),
  so a client can ask `/v1/models` what is running. A mode needs its model files
  ([Setup](#setup), step 2). If they are gone at start (a drive that isn't plugged in), Qwen4 starts instead.
  Qwen4 and Inkling together don't fit a 32 GB drive ([disk space](#disk-space)).
- **More headroom (Inkling):** change `-ub 512` to `-ub 256` in `/root/bin/run-llama-inkling.sh` for
  ~850 MB more free RAM. Prompts then read in somewhat slower. Then
  `systemctl restart llama-server`. For Qwen4, change the `BATCH="-ub 512 -b 1024"` part of `run-llama-qwen4.sh` instead.
- **Rebuilding** (new patches or a new llama.cpp commit): `llm-mode off`, `build-llama.sh`,
  `llm-mode on`. The build needs the memory the server holds.

---

## Troubleshooting

#### Reboots
- **Any reboot drops the jailbreak,** including `systemctl reboot`. Someone has to re-run it at
  the console. Plan maintenance around that.
- **A soft reboot keeps it.** `ps5-kernel try`, like the image's `/boot/efi/kexec.sh`,
  restarts Linux with kexec, without going back to the PS5's firmware. Into a newer kernel, SSH
  was back after about 40 s. Into the same kernel it takes
  about 25 s, which makes it a quick way to pick up a glibc or Mesa update. Never into an older
  kernel (see [step 4](#4-kernel-updates-without-reflashing)).


#### Two NICs in one subnet: ARP flux
Ethernet and Wi-Fi both get addresses in your LAN. By default Linux answers ARP for any of its
addresses on any interface. The router can then learn the wrong MAC for an address, and
NetworkManager reports address conflicts. `92-llm-arp.conf` fixes it.
- **Check the route:** `ip route get <a LAN client>` should say `dev enp64s0f2` (ethernet).


#### Disk space
All the models here take 44.5 GB together (Qwen4 23.9, Inkling 9.1, Inkling IQ3_S 11.4), so a drive of
64 GB or more holds them side by side. A 32 GB drive fits the debloated Ubuntu, the build and one model:
- **Qwen4** (23.9 GB) leaves ~1 GB free. Nothing else fits beside it, and the build needs about
  1 GB, so run `apt clean` and `journalctl --vacuum-size=100M` before rebuilding.
- **Inkling** (9.1 GB, or 11.4 GB for IQ3_S) leaves room to spare. A second drive for
  `/root/models` (symlinked) works too; NTFS works (`ntfs3`, see [Setup](#setup), step 2).

#### Out of memory
Pinned GPU memory can't be swapped. `oom.conf` has systemd-oomd kill llama-server first under
sustained memory pressure, so SSH stays reachable. A sudden spike gets the kernel's own OOM
killer instead, and systemd restarts the server. With Inkling at 262K, switch to `-ub 256` (see
[Day to day](#day-to-day)). With Qwen4, keep `kho=off` and `--ctx-checkpoints 1`, and don't add
its vision projector or MTP drafting at 262K. If it still runs short, use `-ub 256`.

#### Temperatures
`cat /sys/class/hwmon/hwmon*/temp1_input` gives the CPU temperature in millidegrees (`k10temp`).
On kernel 7.1 Linux sees no GPU temperature and no fan speed. 7.3 adds the GPU's sensors and the
fan's duty.
On 7.1, keep `ps5fan.service` enabled whenever `ps5boost.service` is: boost without the fan is
asking for trouble. On 7.3 the kernel runs the fan, so `ps5fan.service` has nothing to do.

How the fan is controlled depends on the kernel. [`ps5-fan`](bin/ps5-fan) handles both,
and the dashboard's fan buttons call it:

```bash
ps5-fan                 # chip temperature, target, mode, boost (on 7.3 also the duty and the curve)
ps5-fan target 80       # spin up sooner and harder (90: later and quieter)
ps5-fan max             # full speed
ps5-fan auto            # back to automatic and the target the console booted with
ps5-fan pwm 150         # 7.3 only: a fixed duty, 0-255
```

- **Kernel 7.1:** the console's fan controller holds the chip at a target temperature, 91 °C
  after `ps5_control --fan on` (`ps5fan.service`). That's why the fan stays quiet under load.
  Every mode change resets the target. `ps5_control --fan max` alone only sets it to 86 °C, so
  `ps5-fan max` also sets 50 °C. Targets go from 0 to 100 °C. Linux can't set a fixed speed.
- **Kernel 7.3:** the kernel drives the fan from a curve on the SoC sensor. The fan runs at 10 %
  at 50 °C and full speed at 87 °C, stops below 45 °C, and goes to full speed at 90 °C whatever
  the curve says. Here the target is the curve's top point: `ps5-fan target 80` shifts the whole
  curve so full speed comes at 80 °C (42-90). `ps5fan.service` skips itself on 7.3 (the
  `ps5fan.service.d` drop-in), since the controller's servo pattern would fight the kernel.
  With no 7.1 left, it can go: `systemctl disable ps5fan` and delete
  `/etc/systemd/system/ps5fan.service` and its drop-in. `ps5boost.service` stays.
- **A quieter fan (kernel 7.3):** `ps5-fan-target.service` sets the target to 90 °C at every boot. Over a
  180K-token prompt and three coding turns the fan averaged 46% instead of 50%, and the chip 71 °C instead of
  69 (73 at most), well below the 85 °C where the GPU starts to throttle. In a hot room, or with
  dust in the console, leave it at the kernel's 87: `systemctl disable --now ps5-fan-target && ps5-fan auto`.
- **Nothing else survives a reboot.**

---

## Repository layout

```
bin/
  build-llama.sh                Vulkan build at a pinned commit, patches/ applied in order
  fetch-models.sh               a model from Hugging Face, checksummed (MODEL=qwen4|inkling|inkling-iq3s)
  run-llama.sh                  what the service runs: starts the mode picked with llm-mode
  run-llama-qwen4.sh            the llama-server flags: Qwen4-35B-A3B, 262K, text only (the default)
  run-llama-qwen4-drafting.sh   the same model with MTP drafting, 200K
  run-llama-inkling.sh          Inkling-2-Mini UD-IQ2_XXS, 262K with vision
  run-llama-inkling-iq3s.sh     Inkling-2-Mini GSQ-RCO IQ3_S, 128K text only (64K with vision)
  llm-mode                      on / off / status, or pick the mode
  wait-gpu                      runs before llama-server: waits until llama.cpp sees the GPU
  ps5-fan                       fan target / full speed / back to automatic (kernel 7.1 and 7.3)
  ps5-kernel                    kernel updates from ps5-linux-patches releases (M.2 SSD included)
patches/
  01-vulkan-fa-dequant-kv-cap.patch         GGML_VK_FA_DEQUANT_KV_MAX_MB caps the FA K/V scratch
  02-pr33488-vecq-trip-count.patch          upstream PR #33488, not merged yet (mat-vec loop count)
system/                       Part 0: tuning for the console, and the llama-server unit
  sysctl.d/90-llm-memory.conf   vm.min_free_kbytes
  sysctl.d/91-llm-net.conf      BBR + fq, no slow start after idle
  sysctl.d/92-llm-arp.conf      ARP flux fix (ethernet + Wi-Fi in one subnet)
  modules-load.d/bbr.conf
  zram-generator.conf           compressed swap
  systemd/llama-server.service  the API on :1234
  systemd/oom.conf              drop-in for llama-server: systemd-oomd kills it first
  systemd/ps5-stage-firmware.service.d/ordering.conf   fixes a boot ordering cycle in the image
  systemd/ps5-fan-target.service                       fan target 90 °C at boot (kernel 7.3, optional)
  systemd/ps5fan.service.d/kernel-7.1-only.conf        ps5_control --fan only on kernel 7.1
dash/                         the web dashboard on :80 and :50080
docs/screenshots/             the dashboard images in this README
```

## Credits

- **[ps5-linux](https://github.com/ps5-linux)**: the loader, kernel patches, Ubuntu image and
  `ps5-linux-tools`.
- **[soniciso1/ps5-linux-loader](https://github.com/soniciso1/ps5-linux-loader)**: the 13.60
  loader build that worked on our console.
- **[llama.cpp](https://github.com/ggml-org/llama.cpp)**: the Vulkan backend, pwilkin's
  indexed-bias flash attention (PR #32740) and Ruben Ortlam's Vulkan kernel for it (#32898), which
  make Inkling's long context fit; and the authors of the Vulkan PRs in patch 02 (#33745, #33170,
  #33287, #33286, #33488).
- **[Qwen](https://huggingface.co/Qwen/Qwen4-35B-A3B)** for Qwen4-35B-A3B (Apache-2.0), and
  **[unsloth](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF)** for its GGUF quants.
- **[Thinking Machines](https://huggingface.co/thinkingmachines/Inkling-2-Mini)** for Inkling-2-Mini,
  **[unsloth](https://huggingface.co/unsloth/Inkling-2-Mini-GGUF)** for its GGUF quants, and
  **[ISTA-DASLab](https://huggingface.co/ISTA-DASLab/Inkling-2-Mini-GSQ-RCO-GGUF)** for the GSQ-RCO
  IQ3_S.
- **[wadsmi](https://github.com/wadsmi/ps5-llama)**, whose fork gave us the build-tool list, the audio and printing
  purge, the on-demand GPU clock, the 90 °C fan target and the idea of drafting at 200K.

## Warranty

None whatsoever. This was a hobby project for me that I decided to upload for whoever could benefit from it. You use it entirely at your own risk & discretion. Pull requests welcome :)

Sony and PlayStation are trademarks of Sony Interactive Entertainment Inc. This is an independent hobby
project, not affiliated with, endorsed by or sponsored by Sony.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Coffee

Did this make you happy? I'd love to do more development like this! Please donate to show your support :)

**PayPal:** [![Donate](https://img.shields.io/badge/Donate-PayPal-green.svg)](https://www.paypal.com/donate/?business=2CGE77L7BZS3S&no_recurring=0)  
**BTC:** `1Q4QkBn2Rx4hxFBgHEwRJXYHJjtfusnYfy`  
**XMR:** `4AfeGxGR4JqDxwVGWPTZHtX5QnQ3dTzwzMWLBFvysa6FTpTbz8Juqs25XuysVfowQoSYGdMESqnvrEQ969nR9Q7mEgpA5Zm`
