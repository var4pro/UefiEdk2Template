# ===========================================================================
# UEFI EDK2 template - build, run and test helper
# ===========================================================================

SHELL := /bin/bash

.DELETE_ON_ERROR:
# Goals run one at a time, so "make clean build" can't run both at once.
# EDK2's build is parallel on its own (-n 0 = one thread per CPU).
.NOTPARALLEL:
.DEFAULT_GOAL := all

-include $(CURDIR)/local.mk

include mk/helpers.mk
include mk/driver.mk
include mk/unit.mk
include mk/analyzer.mk
include mk/fuzz.mk
include mk/dev.mk
include mk/checks.mk
