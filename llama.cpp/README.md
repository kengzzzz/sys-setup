# llama.cpp server

## Build

The host needs the NVIDIA driver and `nvidia-container-toolkit`. Check GPU containers:

```sh
docker run --rm --gpus all nvidia/cuda:13.5.0-base-ubuntu24.04 nvidia-smi
docker compose build llama-server
```

If CUDA fails in Docker after a GPU or driver change, run
`sudo nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml`.

The build pins the llama.cpp commit and CUDA image, and targets only `sm_120a`, the
RTX 50 series.

## Configure

Copy `.env.example` to `.env` and edit it.

- The model is `UD-Q4_K_XL` from `unsloth/Qwen4-35B-A3B-GGUF`. Its second file is the
  11 GB n-gram table, which stays in host memory and is read on demand.
- `LLAMA_ARG_OFFLINE=1` serves the cached model without checking the repo. Set it to
  `0` for the first download or a model change.
- The model is 25 GB, so all expert weights stay in pinned host memory. A 5.5 GB MoE
  cache keeps the most used experts on the GPU, which doubles decode speed.
- Defaults: 256K context, Q4_0 K/V cache, ubatch 2048. MTP is off, since it gains little
  on this MoE model and its 2 GB would come out of the MoE cache.
- `--slot-prompt-similarity` is set in the Compose `command`, since it has no env
  variable.
- `TS_AUTHKEY` is the Tailscale auth key for the sidecar. `HF_TOKEN` is only for a
  gated model repo.
- llama.cpp ignores misspelled `LLAMA_ARG_*` names without a warning. Use
  `LLAMA_ARG_TEMPERATURE`, not `LLAMA_ARG_TEMP`.

## Run

```sh
docker compose up -d
```

The API is at `http://llama.keng-pc.com:8080/v1` on the Tailscale node
`llama-server`, and at `127.0.0.1:${LLAMA_ARG_PORT}` on the host.

`llama-toggle.sh start` or `stop` controls the server. To do that from the app
launcher, link the desktop entry once:

```sh
ln -sf "$PWD/llama-cpp-toggle.desktop" ~/.local/share/applications/
```

## OpenCode

The config is in the dotfiles `opencode` Stow package. It uses
`llamacpp/qwen4-35b-a3b`. The reasoning variants are `low`, `high`, `xhigh` and
`none`. The effort is in the first line of the prompt, so changing it in a session
reprocesses the whole prompt. Run `opencode reload` after you edit the config.

## Benchmark

Stop the server, then run `benchmark/run-bench.sh`. It runs each arm in
`BENCHMARK_ARMS` (default `default`) through `benchmark/agent-bench.py`, which
replays OpenCode's prompt and tools. Each other arm is a `<name>.env` overlay on
`.env`. It measures decode speed, prefill at up to 250K tokens, cache hits in an agent
session and VRAM use.

Results go to `benchmark/summary.md` and `benchmark/results/`. To compare arms from
separate runs:

```sh
benchmark/agent-bench.py --report benchmark/summary.md --results-dir benchmark/results <arm>...
```
