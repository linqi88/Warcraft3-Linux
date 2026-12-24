.PHONY: all test check doctor install-deps setup-wow64 clean

all: test

test: check

check:
	@/bin/bash "$(CURDIR)/tests/verify-runtime.sh"

doctor:
	@/bin/bash "$(CURDIR)/war3-linux" doctor

install-deps:
	@/bin/bash "$(CURDIR)/scripts/install-deps.sh"

setup-wow64:
	@/bin/bash "$(CURDIR)/war3-linux" setup --install-wow64

clean:
	rm -rf .runtime logs screenshots
