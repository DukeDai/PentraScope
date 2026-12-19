SHELL := /bin/bash

.PHONY: check install recon scan clean

check:
	@bash scripts/env-check.sh

install:
	@bash scripts/install-tools.sh

recon:
	@bash scripts/recon.sh

scan:
	@bash scripts/scan.sh

clean:
	@rm -rf recon scan
