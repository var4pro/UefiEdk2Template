# ===========================================================================
# UNIT HOST-BASED TESTS
# ===========================================================================
UT_DIR_V              := tests/unit
UT_INF_FILES_V        := $(sort $(wildcard $(CURDIR)/$(UT_DIR_V)/*.inf))
UT_DSC_FILES_V        := $(sort $(wildcard $(CURDIR)/$(UT_DIR_V)/*.dsc))
UT_INF_FILE_V         := $(firstword $(UT_INF_FILES_V))
UT_DSC_FILE_V         := $(firstword $(UT_DSC_FILES_V))
UT_BASE_NAME_V        := $(call get-define,$(UT_INF_FILE_V),BASE_NAME)
UT_PLATFORM_NAME_V    := $(call get-define,$(UT_DSC_FILE_V),PLATFORM_NAME)
UT_OUTPUT_DIRECTORY_V := $(call get-define,$(UT_DSC_FILE_V),OUTPUT_DIRECTORY)
UT_TARGET_V           ?= NOOPT

# Passed to edk2-build (same idea as DSC_V / ROOT_MODULE_INF_V)
UT_DSC_V        := $(PKG_DIR_V)/$(UT_DIR_V)/$(notdir $(UT_DSC_FILE_V))
UT_MODULE_INF_V := $(UT_DIR_V)/$(notdir $(UT_INF_FILE_V))

UT_BUILD_OUT_V  = $(call abs-out-dir,$(UT_OUTPUT_DIRECTORY_V))/$(UT_TARGET_V)_$(TOOLCHAIN_V)/$(ARCH_V)
UT_MODULE_DIR_V = $(UT_BUILD_OUT_V)/$(PKG_DIR_V)/$(basename $(UT_MODULE_INF_V))
UT_BIN_V        = $(UT_BUILD_OUT_V)/$(UT_BASE_NAME_V)

UNIT_TEST_C_FILES_V   := $(shell find $(UT_DIR_V)/src -type f -name "*.c" 2>/dev/null)
UNIT_TEST_H_FILES_V   := $(shell find $(UT_DIR_V)/include -type f -name "*.h" 2>/dev/null)
UNIT_TEST_SRC_FILES_V := $(UNIT_TEST_C_FILES_V) $(UNIT_TEST_H_FILES_V)

UT_GOALS_V := build-unit-test copy-unit-test run-unit-test clean-unit-test deep-build deep-clean hook-check deep-format-check-all

ifneq ($(call goal-in,$(UT_GOALS_V)),)
$(call check-project,$(UT_DIR_V),$(UT_INF_FILES_V),$(UT_DSC_FILES_V),$(UT_BASE_NAME_V),$(UT_PLATFORM_NAME_V),$(UT_OUTPUT_DIRECTORY_V))
endif

.PHONY: build-unit-test copy-unit-test run-unit-test clean-unit-test

build-unit-test:
	@$(call edk2-build,$(UT_DSC_V),$(UT_TARGET_V),$(UT_MODULE_INF_V))

copy-unit-test: build-unit-test
	@if [ ! -f "$(UT_BIN_V)" ]; then \
        echo "[ERROR] $(UT_BIN_V) not found"; exit 1; \
    fi
	cp -f "$(UT_BIN_V)" ./$(UT_BASE_NAME_V)

run-unit-test: copy-unit-test
	ASAN_OPTIONS=detect_leaks=0 UBSAN_OPTIONS=print_stacktrace=1 ./$(UT_BASE_NAME_V)

clean-unit-test:
	rm -rf $(UT_MODULE_DIR_V) $(UT_BIN_V)
	rm -f ./$(UT_BASE_NAME_V)
