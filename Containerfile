# Linux build/test image for Koe (Podman or Docker compatible)
FROM docker.io/library/gcc:15

RUN apt-get update \
 && apt-get install -y --no-install-recommends cmake ninja-build gdb libcurl4-openssl-dev ca-certificates \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /work/Koe
CMD ["bash"]
