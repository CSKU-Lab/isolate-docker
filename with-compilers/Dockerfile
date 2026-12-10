FROM cskulab/isolate

ENV DEBIAN_FRONTEND=noninteractive

# TARGETARCH is provided by buildx (amd64 / arm64) and matches Go's naming.
ARG TARGETARCH

# ---------------------------------------------------------------------------
# Base tooling
# ---------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
	ca-certificates \
	curl \
	&& rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------
# Python via uv (python-build-standalone), exact versions so rebuilds match:
# 3.11.18, 3.14.10 (default) and 3.15.2. Bump them here deliberately.
# Base image is Debian bookworm (no 3.14 in apt, deadsnakes is Ubuntu-only), so
# uv fetches self-contained multi-arch builds into a shared, world-readable dir.
# It must live under /usr: isolate only bind-mounts /bin, /lib*, /usr, /box,
# /proc, /dev and /tmp into the sandbox, so a symlink into /opt would dangle.
# /usr/local/bin precedes /usr/bin on PATH, so submissions resolve
# `python3`/`python` to 3.14 while distro tooling keeps its own python.
# Each version is also linked as python3.X so a runner picks it by name
# (e.g. run script `python3.11 main.py`). Runners must call the interpreter
# directly, not `uv run`: uv needs a writable cache and may try to download.
# ---------------------------------------------------------------------------
ENV UV_PYTHON_INSTALL_DIR=/usr/local/python
RUN curl -LsSf https://astral.sh/uv/install.sh \
		| env UV_INSTALL_DIR=/usr/local/bin INSTALLER_NO_MODIFY_PATH=1 sh \
	&& uv python install 3.11.18 3.14.10 3.15.2 \
	&& ln -sf "$(uv python find 3.11.18)" /usr/local/bin/python3.11 \
	&& ln -sf "$(uv python find 3.14.10)" /usr/local/bin/python3.14 \
	&& ln -sf "$(uv python find 3.15.2)" /usr/local/bin/python3.15 \
	&& ln -sf "$(uv python find 3.14.10)" /usr/local/bin/python3 \
	&& ln -sf "$(uv python find 3.14.10)" /usr/local/bin/python \
	&& chmod -R a+rX /usr/local/python

# ---------------------------------------------------------------------------
# C / C++ (C17 / C++17 capable — std selected by the task's build script)
# Java 17, NodeJS
#
# Debian routes cc/c++/java/javac through /etc/alternatives, and isolate does
# not mount /etc into the sandbox, so those symlinks dangle there. Point
# /usr/local/bin (earlier on PATH) straight at the real binaries. `cc` is also
# the linker rustc invokes. The JDK likewise links its config (conf/security/
# java.security, lib/jvm.cfg, …) into /etc/java-17-openjdk: replace those links
# with copies of the files or java/javac fail to start in the sandbox.
# ---------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
	gcc \
	g++ \
	openjdk-17-jdk \
	nodejs \
	&& rm -rf /var/lib/apt/lists/* \
	&& for c in cc c++ java javac; do ln -sf "$(readlink -f "/usr/bin/$c")" "/usr/local/bin/$c"; done \
	&& find /usr/lib/jvm -type l -lname '/etc/*' | while read -r l; do \
		t="$(readlink -f "$l")"; if [ -f "$t" ]; then cp --remove-destination "$t" "$l"; fi; \
	done

# ---------------------------------------------------------------------------
# Go (latest stable, official tarball, multi-arch)
# ---------------------------------------------------------------------------
RUN GO_VERSION="$(curl -sSL https://go.dev/VERSION?m=text | head -n1)" \
	&& curl -sSL "https://go.dev/dl/${GO_VERSION}.linux-${TARGETARCH}.tar.gz" -o /tmp/go.tar.gz \
	&& rm -rf /usr/local/go \
	&& tar -C /usr/local -xzf /tmp/go.tar.gz \
	&& rm /tmp/go.tar.gz \
	&& ln -sf /usr/local/go/bin/go /usr/local/bin/go \
	&& ln -sf /usr/local/go/bin/gofmt /usr/local/bin/gofmt
ENV PATH="/usr/local/go/bin:${PATH}"
# Prebuilt standard library cache. Every sandbox starts with an empty GOCACHE,
# so a plain `go build` recompiles the runtime and std each time (~7s on 2 CPUs,
# 20s+ on a busy worker). Go runners copy this in first:
#   mkdir -p "$HOME/.cache" && cp -r /usr/local/go-cache "$HOME/.cache/go-build"
# which cuts a small build to ~0.35s. It is copied, never shared writable, so
# one submission cannot plant objects in another's cache. Built after gcc is
# installed, so its cgo settings match the sandbox and the entries are hits.
RUN GOCACHE=/usr/local/go-cache go build std \
	&& chmod -R a+rX /usr/local/go-cache
# Writable, world-accessible GOCACHE so the sandbox user can build.
ENV GOCACHE=/tmp/go-cache GOPATH=/tmp/go

# ---------------------------------------------------------------------------
# Rust — installed under /usr/local (visible inside the sandbox, see Python).
# Symlink the real toolchain binaries, not the rustup proxies in $CARGO_HOME/bin:
# the proxies need RUSTUP_HOME/HOME, which the sandbox env does not have.
# ---------------------------------------------------------------------------
ENV RUSTUP_HOME=/usr/local/rust CARGO_HOME=/usr/local/rust
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
	| sh -s -- -y --no-modify-path --profile minimal \
	&& chmod -R a+rX /usr/local/rust \
	&& for b in "$(/usr/local/rust/bin/rustc --print sysroot)"/bin/*; do ln -sf "$b" /usr/local/bin/; done
ENV PATH="/usr/local/rust/bin:${PATH}"

CMD ["/bin/bash", "-c", "tail -f > /dev/null"]
