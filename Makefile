BASE_IMAGE ?= cskulab/isolate
COMPILERS_IMAGE ?= cskulab/isolate-with-compilers

.PHONY: build base with-compilers

# Build both images. with-compilers is `FROM cskulab/isolate`, so base goes first.
build: base with-compilers

# Build context is the repo root: base/Dockerfile copies ./config and
# ./container-extra-config.sh from it.
base:
	@docker build -f base/Dockerfile -t $(BASE_IMAGE) .

with-compilers: base
	@docker build -f with-compilers/Dockerfile -t $(COMPILERS_IMAGE) .
