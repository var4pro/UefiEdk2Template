	# ===========================================================================
# FUZZING: AFL++ (afl-gcc-fast) host-based, same build model as the unit tests
# ===========================================================================
FZ_DIR_V              := tests/fuzz
FZ_INF_FILES_V        := $(sort $(wildcard $(CURDIR)/$(FZ_DIR_V)/*.inf))
FZ_DSC_FILES_V        := $(sort $(wildcard $(CURDIR)/$(FZ_DIR_V)/*.dsc))
FZ_INF_FILE_V         := $(firstword $(FZ_INF_FILES_V))
FZ_DSC_FILE_V         := $(firstword $(FZ_DSC_FILES_V))
FZ_BASE_NAME_V        := $(call get-define,$(FZ_INF_FILE_V),BASE_NAME)
FZ_PLATFORM_NAME_V    := $(call get-define,$(FZ_DSC_FILE_V),PLATFORM_NAME)
FZ_OUTPUT_DIRECTORY_V := $(call get-define,$(FZ_DSC_FILE_V),OUTPUT_DIRECTORY)
FUZZ_C_FILES_V   := $(shell find $(FZ_DIR_V)/src -type f -name "*.c" 2>/dev/null)
FUZZ_H_FILES_V   := $(shell find $(FZ_DIR_V)/include -type f -name "*.h" 2>/dev/null)
FUZZ_SRC_FILES_V := $(FUZZ_C_FILES_V) $(FUZZ_H_FILES_V)
# host-based builds only support NOOPT
override FZ_TARGET_V  := NOOPT

#for edk2-build
FZ_DSC_V        := $(PKG_DIR_V)/$(FZ_DIR_V)/$(notdir $(FZ_DSC_FILE_V))
FZ_MODULE_INF_V := $(FZ_DIR_V)/$(notdir $(FZ_INF_FILE_V))

FZ_BUILD_OUT_V  = $(call abs-out-dir,$(FZ_OUTPUT_DIRECTORY_V))/$(FZ_TARGET_V)_$(TOOLCHAIN_V)/$(ARCH_V)
FZ_MODULE_DIR_V = $(FZ_BUILD_OUT_V)/$(PKG_DIR_V)/$(basename $(FZ_MODULE_INF_V))
FZ_BIN_V        = $(FZ_BUILD_OUT_V)/$(FZ_BASE_NAME_V)

# FZ_TIME_V:  seconds to fuzz (empty = until Ctrl+C)   FZ_ARGS_V: extra afl-fuzz args
# FZ_INPUT_V: file for repro-fuzz                      
FZ_CC_V        ?= afl-gcc-fast
FZ_AFL_FUZZ_V  ?= afl-fuzz

FZ_TIME_V      ?=
FZ_ARGS_V      ?=
FZ_INPUT_V     ?=
FZ_CORPUS_V    := $(CURDIR)/$(FZ_DIR_V)/corpus
FZ_OUT_V       ?= $(CURDIR)/logs/fuzz
# core_pattern -> systemd-coredump makes afl-fuzz refuse to start without the 2nd variable
FZ_AFL_ENV_V   ?= AFL_SKIP_CPUFREQ=1 AFL_I_DONT_CARE_ABOUT_MISSING_CRASHES=1 AFL_AUTORESUME=1
FZ_REPRO_ENV_V ?= ASAN_OPTIONS=detect_leaks=1:symbolize=1 UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1
FZ_DEFINES_V    = -D FUZZ_CC=$(FZ_CC_V)

FZ_GOALS_V := build-fuzz copy-fuzz run-fuzz repro-fuzz clean-fuzz

ifneq ($(call goal-in,$(FZ_GOALS_V)),)
$(call check-project,$(FZ_DIR_V),$(FZ_INF_FILES_V),$(FZ_DSC_FILES_V),$(FZ_BASE_NAME_V),$(FZ_PLATFORM_NAME_V),$(FZ_OUTPUT_DIRECTORY_V))
endif
ifneq ($(call goal-in,build-fuzz copy-fuzz run-fuzz repro-fuzz),)
$(call need-cmd,$(FZ_CC_V),install AFL++ or set FZ_CC_V)
endif
ifneq ($(call goal-in,run-fuzz),)
$(call need-cmd,$(FZ_AFL_FUZZ_V),install AFL++ or set FZ_AFL_FUZZ_V)
endif
ifneq ($(call goal-in,repro-fuzz),)
$(call need,$(strip $(FZ_INPUT_V)),Set FZ_INPUT_V=<file> (for example one from logs/fuzz/default/crashes))
endif

.PHONY: build-fuzz copy-fuzz run-fuzz repro-fuzz clean-fuzz

build-fuzz: override EXTRA_FLAGS_V += $(FZ_DEFINES_V)
build-fuzz:
	@export AFL_QUIET=1 && $(call edk2-build,$(FZ_DSC_V),$(FZ_TARGET_V),$(FZ_MODULE_INF_V))

copy-fuzz: build-fuzz
	@if [ ! -f "$(FZ_BIN_V)" ]; then \
        echo "[ERROR] $(FZ_BIN_V) not found"; exit 1; \
    fi
	cp -f "$(FZ_BIN_V)" ./$(FZ_BASE_NAME_V)

run-fuzz: copy-fuzz
	@[ -n "$$(ls -A $(FZ_CORPUS_V) 2>/dev/null)" ] || { echo "[ERROR] No seed inputs in $(FZ_CORPUS_V)"; exit 1; }
	@mkdir -p $(FZ_OUT_V)
	$(FZ_AFL_ENV_V) $(FZ_AFL_FUZZ_V) -i $(FZ_CORPUS_V) -o $(FZ_OUT_V) \
        $(if $(strip $(FZ_TIME_V)),-V $(FZ_TIME_V)) $(FZ_ARGS_V) -- ./$(FZ_BASE_NAME_V)

repro-fuzz: copy-fuzz
	@[ -f "$(FZ_INPUT_V)" ] || { echo "[ERROR] FZ_INPUT_V='$(FZ_INPUT_V)' not found"; exit 1; }
	$(FZ_REPRO_ENV_V) ./$(FZ_BASE_NAME_V) < "$(FZ_INPUT_V)"

# logs/fuzz (corpus queue + crashes) is kept on purpose, delete it by hand
clean-fuzz:
	rm -rf $(FZ_MODULE_DIR_V) $(FZ_BIN_V)
	rm -f ./$(FZ_BASE_NAME_V)
