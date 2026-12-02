ARG DEBIAN_IMAGE_DIGEST

FROM debian@${DEBIAN_IMAGE_DIGEST}

RUN apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
    bc bison build-essential ca-certificates clang cpio flex git kmod libelf-dev libssl-dev \
    lld llvm pahole python3 zstd && \
    rm -rf /var/lib/apt/lists/* && \
    useradd -m builder

ARG KERNEL_GIT_REMOTE=https://github.com/raspberrypi/linux.git
ARG KERNEL_REF

WORKDIR /src

RUN test -n "${KERNEL_REF}" && \
    git init -q && \
    git remote add origin "${KERNEL_GIT_REMOTE}" && \
    git fetch --depth 1 origin "${KERNEL_REF}" && \
    git checkout -q FETCH_HEAD
