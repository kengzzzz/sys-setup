# Coding-agent benchmark

- Timestamp (UTC): `2026-12-25T07:56:01Z`
- GPU: `NVIDIA GeForce RTX 5080, 16303 MiB, 620.85.02`
- Image revision: `5090ef2882aa8c665218b633b840ef48afd186c0`
- Workload prefix: OpenCode system prompt + tool schemas (`benchmark/fixtures/opencode-prefix.json`)
- Agent session: 3000-token tool results appended until ~65536 tokens
- Decode: 2 x 9 short chat prompts, 192 tokens, temperature 0

## Arms

- `b59b7165`: Qwen4-35B-A3B UD-Q4_K_XL on image 59b7165 (CUDA 13.5.0) with the settings before 2026-12-25: all experts in pinned host memory (`--cpu-moe`), 5.5 GB MoE cache, 256K context, ubatch 2048
- `default`: Qwen4-35B-A3B UD-Q4_K_XL on image 5090ef2 (CUDA 13.5.0) with the settings before 2026-12-25 (ubatch 2048, 5.5 GB MoE cache); run twice on 2026-12-25, second run shown
- `fit4k`: Qwen4-35B-A3B UD-Q4_K_XL on image 5090ef2 (CUDA 13.5.0), ubatch 4096, cache sized by `--moe-cache-fit` (6.6 GB), now in `.env`; run twice on 2026-12-25, second run shown
- `fit8k`: Qwen4-35B-A3B UD-Q4_K_XL on image 5090ef2 (CUDA 13.5.0), ubatch 8192, cache sized by `--moe-cache-fit` (4.6 GB); run twice on 2026-12-25, second run shown

## Settings

| Metric | `b59b7165` | `default` | `fit4k` | `fit8k` |
| --- | ---: | ---: | ---: | ---: |
| model file | `Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf` | `Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf` | `Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf` | `Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf` |
| `LLAMA_ARG_CTX_SIZE` | `262144` | `262144` | `262144` | `262144` |
| `LLAMA_ARG_UBATCH` | `2048` | `2048` | `4096` | `8192` |
| `LLAMA_ARG_N_PARALLEL` | `1` | `1` | `1` | `1` |
| `LLAMA_ARG_CPU_MOE` | `on` | `on` | `on` | `on` |
| `LLAMA_ARG_N_CPU_MOE` | `-` | `-` | `-` | `-` |
| `LLAMA_ARG_MOE_CACHE_MIB` | `5632` | `5632` | `0` | `0` |
| `LLAMA_ARG_CACHE_TYPE_K` | `q4_0` | `q4_0` | `q4_0` | `q4_0` |
| `LLAMA_ARG_CACHE_TYPE_V` | `q4_0` | `q4_0` | `q4_0` | `q4_0` |
| `LLAMA_ARG_CACHE_RAM` | `16384` | `16384` | `16384` | `16384` |
| `LLAMA_ARG_SPEC_TYPE` | `-` | `-` | `-` | `-` |
| `command` | `--slot-prompt-similarity 0.5` | `--slot-prompt-similarity 0.5` | `--slot-prompt-similarity 0.5` | `--slot-prompt-similarity 0.5` |

## Results

| Metric | `b59b7165` | `default` | `fit4k` | `fit8k` |
| --- | ---: | ---: | ---: | ---: |
| Decode, short prompts (tok/s) | 118.33 | 129.82 | 133.87 | 128.80 |
| MTP draft acceptance | - | - | - | - |
| Prefill 8K cold (tok/s) | 3318 | 3183 | 4307 | 5444 |
| Prefill 32K cold (tok/s) | 3155 | 3265 | 4479 | 5546 |
| Prefill 64K cold (tok/s) | 3193 | 3247 | 4318 | 5435 |
| Prefill 120K cold (tok/s) | 3028 | 3146 | 4241 | 5168 |
| Prefill 200K cold (tok/s) | 2978 | 3005 | 4072 | 4856 |
| Prefill 250K cold (tok/s) | 2834 | 2863 | 4024 | 4650 |
| Time to first token 8K cold (s) | 2.46 | 2.56 | 1.89 | 1.50 |
| Time to first token 32K cold (s) | 10.00 | 9.66 | 7.04 | 5.69 |
| Time to first token 64K cold (s) | 19.75 | 19.41 | 14.60 | 11.60 |
| Time to first token 120K cold (s) | 39.09 | 37.62 | 27.91 | 22.91 |
| Time to first token 200K cold (s) | 67.91 | 67.34 | 49.69 | 41.67 |
| Time to first token 250K cold (s) | 88.43 | 87.47 | 62.22 | 53.85 |
| Decode at 8K depth (tok/s) | 102.47 | 121.48 | 114.09 | 110.42 |
| Decode at 32K depth (tok/s) | 94.12 | 117.77 | 117.55 | 113.91 |
| Decode at 64K depth (tok/s) | 87.30 | 116.87 | 118.19 | 113.64 |
| Decode at 120K depth (tok/s) | 70.28 | 118.20 | 118.14 | 110.57 |
| Decode at 200K depth (tok/s) | 56.36 | 107.86 | 112.86 | 110.29 |
| Decode at 250K depth (tok/s) | 50.42 | 108.99 | 113.36 | 105.49 |
| Agent loop: steps | 16 | 16 | 16 | 16 |
| Agent loop: cache hit ratio | 0.909 | 0.909 | 0.909 | 0.909 |
| Agent loop: mean new tokens per step | 3292 | 3292 | 3292 | 3292 |
| Agent loop: mean prefill per step (s) | 1.23 | 1.26 | 0.84 | 0.85 |
| Agent loop: max prefill per step (s) | 1.74 | 1.77 | 1.38 | 1.08 |
| Resume after title request: tokens re-processed | 718 | 718 | 718 | 718 |
| Resume after title request: prefill (s) | 0.47 | 0.48 | 0.45 | 0.48 |
| New session, shared prefix: tokens processed | 2040 | 2040 | 4088 | 21 |
| Switch back to first session: tokens re-processed | 22 | 22 | 22 | 22 |
| Switch back to first session: prefill (s) | 0.10 | 0.09 | 0.08 | 0.09 |
| Early-history edit (miss): tokens re-processed | 55881 | 55884 | 57932 | 53865 |
| Early-history edit (miss): prefill (s) | 18.60 | 18.08 | 13.64 | 10.88 |
| Idle process VRAM (MiB) | 12,822 | 11,398 | 13,444 | 13,414 |
| Peak process VRAM (MiB) | 13,090 | 11,566 | 13,674 | 13,788 |
| Peak GPU used incl. desktop (MiB) | 14,379 | 13,068 | 15,146 | 15,259 |
| Min free VRAM during run (MiB) | 1,924 | 3,235 | 1,157 | 1,044 |

## Decode per prompt (tok/s)

| Prompt | `b59b7165` | `default` | `fit4k` | `fit8k` |
| --- | ---: | ---: | ---: | ---: |
| `code_python` | 113.44 | 124.30 | 130.09 | 124.91 |
| `code_cpp` | 117.62 | 127.98 | 134.31 | 127.56 |
| `explain_concept` | 122.07 | 133.89 | 136.56 | 131.09 |
| `summarize` | 113.53 | 126.02 | 129.50 | 122.06 |
| `qa_factual` | 120.52 | 132.09 | 135.70 | 130.00 |
| `translation` | 116.96 | 132.28 | 135.17 | 131.72 |
| `creative_short` | 125.63 | 132.75 | 135.66 | 131.18 |
| `stepwise_math` | 115.00 | 127.57 | 131.91 | 126.25 |
| `refactor` | 113.59 | 124.94 | 128.59 | 125.81 |

## Notes

- Prefill rows force a cache miss by changing the first tool description; decode at depth is measured on the same request.
- Agent rows come from llama.cpp `timings`. Tokens re-processed is `prompt_n`; everything else was reused from the slot, a context checkpoint, or the host prompt cache.
- VRAM is sampled every 0.25 s. GPU used includes the desktop, so free VRAM is what other applications have left.
- Raw results and each arm's exact server environment are in `benchmark/results/`.
