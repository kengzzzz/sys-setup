# Coding-agent benchmark

- Timestamp (UTC): `2026-12-04T07:58:36Z`
- GPU: `NVIDIA GeForce RTX 5080, 16303 MiB, 620.85.02`
- Image revision: `59b716523f1ba73be12a9f0f51eb4c072b7fa523`
- Workload prefix: OpenCode system prompt + tool schemas (`benchmark/fixtures/opencode-prefix.json`)
- Agent session: 3000-token tool results appended until ~65536 tokens
- Decode: 2 x 9 short chat prompts, 192 tokens, temperature 0

## Arms

- `qwen38-default`: the previous stack: Qwen3.8-27B GSQ-RCO IQ3_XXS on image 1a0b56c (CUDA 13.4.3), 128K context, ubatch 512, MTP off; run 2026-10-25 on driver 615.78.08, before the prefill sizing fix, so its long prefill rows are about 6% over target
- `qwen38-mtp`: previous stack with MTP on (80K context), same run as qwen38-default; on the dense model MTP gave +62% decode
- `default`: Qwen4-35B-A3B UD-Q4_K_XL on image 59b7165 (CUDA 13.5.0) with `.env`: all experts in pinned host memory (`--cpu-moe`), 5.5 GB MoE cache, 256K context, ubatch 2048
- `ub4096`: ubatch 4096 with a 4 GB MoE cache, for faster prefill

## Settings

| Metric | `qwen38-default` | `qwen38-mtp` | `default` | `ub4096` |
| --- | ---: | ---: | ---: | ---: |
| model file | `Qwen3.8-27B-GSQ-RCO-IQ3_XXS-mtp.gguf` | `Qwen3.8-27B-GSQ-RCO-IQ3_XXS-mtp.gguf` | `Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf` | `Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf` |
| `LLAMA_ARG_CTX_SIZE` | `131072` | `81920` | `262144` | `262144` |
| `LLAMA_ARG_UBATCH` | `512` | `512` | `2048` | `4096` |
| `LLAMA_ARG_N_PARALLEL` | `1` | `1` | `1` | `1` |
| `LLAMA_ARG_CPU_MOE` | `-` | `-` | `on` | `-` |
| `LLAMA_ARG_N_CPU_MOE` | `-` | `-` | `-` | `40` |
| `LLAMA_ARG_MOE_CACHE_MIB` | `-` | `-` | `5632` | `4096` |
| `LLAMA_ARG_CACHE_TYPE_K` | `q4_0` | `q4_0` | `q4_0` | `q4_0` |
| `LLAMA_ARG_CACHE_TYPE_V` | `q4_0` | `q4_0` | `q4_0` | `q4_0` |
| `LLAMA_ARG_CACHE_RAM` | `16384` | `16384` | `16384` | `16384` |
| `LLAMA_ARG_SPEC_TYPE` | `-` | `draft-mtp` | `-` | `-` |
| `command` | `--slot-prompt-similarity 0.5` | `--slot-prompt-similarity 0.5` | `--slot-prompt-similarity 0.5` | `--slot-prompt-similarity 0.5` |

## Results

| Metric | `qwen38-default` | `qwen38-mtp` | `default` | `ub4096` |
| --- | ---: | ---: | ---: | ---: |
| Decode, short prompts (tok/s) | 60.25 | 97.92 | 118.33 | 106.12 |
| MTP draft acceptance | - | 0.701 | - | - |
| Prefill 8K cold (tok/s) | 1808 | 1734 | 3318 | 4326 |
| Prefill 32K cold (tok/s) | 1654 | 1579 | 3155 | 4161 |
| Prefill 64K cold (tok/s) | 1430 | 1354 | 3193 | 4157 |
| Prefill 120K cold (tok/s) | 1156 | - | 3028 | 4051 |
| Prefill 200K cold (tok/s) | - | - | 2978 | 3860 |
| Prefill 250K cold (tok/s) | - | - | 2834 | 3768 |
| Time to first token 8K cold (s) | 4.64 | 4.84 | 2.46 | 1.88 |
| Time to first token 32K cold (s) | 19.36 | 20.28 | 10.00 | 7.58 |
| Time to first token 64K cold (s) | 46.79 | 49.40 | 19.75 | 15.16 |
| Time to first token 120K cold (s) | 110.14 | - | 39.09 | 29.22 |
| Time to first token 200K cold (s) | - | - | 67.91 | 52.41 |
| Time to first token 250K cold (s) | - | - | 88.43 | 66.50 |
| Decode at 8K depth (tok/s) | 56.06 | 101.30 | 102.47 | 91.27 |
| Decode at 32K depth (tok/s) | 48.98 | 88.18 | 94.12 | 90.80 |
| Decode at 64K depth (tok/s) | 42.22 | 66.76 | 87.30 | 79.42 |
| Decode at 120K depth (tok/s) | 32.95 | - | 70.28 | 63.65 |
| Decode at 200K depth (tok/s) | - | - | 56.36 | 54.69 |
| Decode at 250K depth (tok/s) | - | - | 50.42 | 49.59 |
| Agent loop: steps | 16 | 16 | 16 | 16 |
| Agent loop: cache hit ratio | 0.909 | 0.909 | 0.909 | 0.909 |
| Agent loop: mean new tokens per step | 3298 | 3298 | 3292 | 3292 |
| Agent loop: mean prefill per step (s) | 2.42 | 2.53 | 1.23 | 0.91 |
| Agent loop: max prefill per step (s) | 3.72 | 3.90 | 1.74 | 1.42 |
| Resume after title request: tokens re-processed | 717 | 717 | 718 | 718 |
| Resume after title request: prefill (s) | 0.70 | 0.73 | 0.47 | 0.48 |
| New session, shared prefix: tokens processed | 508 | 508 | 2040 | 4088 |
| Switch back to first session: tokens re-processed | 25 | 25 | 22 | 22 |
| Switch back to first session: prefill (s) | 0.16 | 0.18 | 0.10 | 0.11 |
| Early-history edit (miss): tokens re-processed | 54448 | 54448 | 55881 | 57929 |
| Early-history edit (miss): prefill (s) | 38.85 | 40.72 | 18.60 | 14.52 |
| Idle process VRAM (MiB) | 12,722 | 12,822 | 12,822 | 12,770 |
| Peak process VRAM (MiB) | 13,022 | 13,138 | 13,090 | 13,198 |
| Peak GPU used incl. desktop (MiB) | 13,806 | 13,841 | 14,379 | 13,990 |
| Min free VRAM during run (MiB) | 2,497 | 2,462 | 1,924 | 2,313 |

## Decode per prompt (tok/s)

| Prompt | `qwen38-default` | `qwen38-mtp` | `default` | `ub4096` |
| --- | ---: | ---: | ---: | ---: |
| `code_python` | 59.90 | 98.59 | 113.44 | 102.09 |
| `code_cpp` | 59.91 | 91.97 | 117.62 | 106.11 |
| `explain_concept` | 59.97 | 88.97 | 122.07 | 110.04 |
| `summarize` | 59.95 | 106.84 | 113.53 | 100.85 |
| `qa_factual` | 59.94 | 105.61 | 120.52 | 108.88 |
| `translation` | 60.08 | 94.22 | 116.96 | 102.91 |
| `creative_short` | 60.25 | 88.26 | 125.63 | 112.00 |
| `stepwise_math` | 59.81 | 97.39 | 115.00 | 102.64 |
| `refactor` | 59.48 | 106.88 | 113.59 | 103.55 |

## Notes

- Prefill rows force a cache miss by changing the first tool description; decode at depth is measured on the same request.
- Agent rows come from llama.cpp `timings`. Tokens re-processed is `prompt_n`; everything else was reused from the slot, a context checkpoint, or the host prompt cache.
- VRAM is sampled every 0.25 s. GPU used includes the desktop, so free VRAM is what other applications have left.
- Raw results and each arm's exact server environment are in `benchmark/results/`.
