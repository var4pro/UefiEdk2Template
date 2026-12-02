# ===========================================================================
# UEFI EDK2 template - build, run and test helper
#
# Usage (WORKSPACE_DIR_V = folder containing edk2/, with BaseTools built):
#   make build           WORKSPACE_DIR_V=<ws>                   build the driver (TARGET_V=RELEASE|DEBUG)
#   make run             WORKSPACE_DIR_V=<ws> DISK_DIR_V=<dir>  build, copy as EFI/BOOT/BOOTX64.EFI, start QEMU
#   make run-unit-test   WORKSPACE_DIR_V=<ws>                   build and run the host unit tests
#   make clean | clean-unit-test | deep-clean
#   make generate-flags  WORKSPACE_DIR_V=<ws>                   regenerate compile_flags.txt (clangd/clang-tidy)
#   make analyzer        WORKSPACE_DIR_V=<ws>                   GCC -fanalyzer (LTO link over your objects + ANALYZER_LIBS_V), report filtered to src/ + include/
#   make init            WORKSPACE_DIR_V=<ws>                   first-time setup: git hooks + template remote
#   make print-<VAR>                                            show a variable, e.g. print-BUILD_OUT_V
#   make run-fuzz        WORKSPACE_DIR_V=<ws>                   build the AFL++ fuzzer and fuzz tests/fuzz/corpus -> logs/fuzz (FZ_TIME_V=<sec>)
#   make repro-fuzz      WORKSPACE_DIR_V=<ws> FZ_INPUT_V=<file> rerun one input with ASan/UBSan reports
#   make build-fuzz | clean-fuzz                                FZ_DEMO_BUG_V=1 plants a known bug (to check the setup)
#
#   EXTRA_FLAGS_V="..."  extra args for the EDK2 build, e.g. EXTRA_FLAGS_V="-D SOME_DEFINE=TRUE"
#
# Contract with the .dsc files (root, tests/unit and tests/fuzz):
#   [Components]      $(PKG_DIR)/$(MODULE_INF)  <- both passed by this Makefile via -D
#   OUTPUT_DIRECTORY  literal path, unique per platform (deep-clean deletes it)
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
