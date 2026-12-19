# ===========================================================================
# Fuzzing: AFL++ (afl-gcc-fast) host-based, same build model as the unit tests
# @build-fuzz - appends FUZZ_DEFINES_V to EXTRA_FLAGS_V, sets AFL_QUIET=1, and builds host-based fuzz binary through edk2
# @copy-fuzz - @build-fuzz AND copies output binary to project root
# @run-fuzz - @copy-fuzz AND runs afl-fuzz into FUZZ_OUT_V
# @repro-fuzz - @copy-fuzz AND feeds FUZZ_INPUT_V into the fuzz binary with ASan/UBSan
# @clean-fuzz - cleans fuzz module dir and binaries in build and project root (keeps the rest of the pkg and logs/fuzz)
# ===========================================================================
FUZZ_DIR_V              := tests/fuzz
$(eval $(call gen-platform-vars,FUZZ_,$(FUZZ_DIR_V),NOOPT))
$(eval $(call gen-src-vars,FUZZ_,$(FUZZ_DIR_V)))

# FUZZ_TIME_V:  seconds to fuzz (empty = until Ctrl+C)   FUZZ_ARGS_V: extra afl-fuzz args
# FUZZ_INPUT_V: file for repro-fuzz
FUZZ_CC_V        ?= afl-gcc-fast
FUZZ_AFL_FUZZ_V  ?= afl-fuzz

FUZZ_TIME_V      ?=
FUZZ_ARGS_V      ?=
FUZZ_INPUT_V     ?=
FUZZ_CORPUS_V    := $(CURDIR)/$(FUZZ_DIR_V)/corpus
FUZZ_OUT_V       ?= $(CURDIR)/logs/fuzz
# core_pattern -> systemd-coredump makes afl-fuzz refuse to start without the 2nd variable
FUZZ_AFL_ENV_V   ?= AFL_SKIP_CPUFREQ=1 AFL_I_DONT_CARE_ABOUT_MISSING_CRASHES=1 AFL_AUTORESUME=1
FUZZ_REPRO_ENV_V ?= ASAN_OPTIONS=detect_leaks=1:symbolize=1 UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1
FUZZ_DEFINES_V    = -D FUZZ_CC=$(FUZZ_CC_V)

.PHONY: build-fuzz copy-fuzz run-fuzz repro-fuzz clean-fuzz

build-fuzz: override EXTRA_FLAGS_V += $(FUZZ_DEFINES_V)
build-fuzz: check-workspace check-fuzz-project check-fuzz-cc
	@export AFL_QUIET=1 && $(call edk2-build,$(FUZZ_DSC_V),$(FUZZ_TARGET_V),$(FUZZ_MODULE_INF_V))

copy-fuzz: build-fuzz
	@if [ ! -f "$(FUZZ_BIN_V)" ]; then \
        echo "[ERROR] $(FUZZ_BIN_V) not found"; exit 1; \
    fi
	cp -f "$(FUZZ_BIN_V)" ./$(FUZZ_BASE_NAME_V)

run-fuzz: check-fuzz-run copy-fuzz
	@mkdir -p $(FUZZ_OUT_V)
	$(FUZZ_AFL_ENV_V) $(FUZZ_AFL_FUZZ_V) -i $(FUZZ_CORPUS_V) -o $(FUZZ_OUT_V) \
        $(if $(strip $(FUZZ_TIME_V)),-V $(FUZZ_TIME_V)) $(FUZZ_ARGS_V) -- ./$(FUZZ_BASE_NAME_V)

repro-fuzz: check-fuzz-repro copy-fuzz
	$(FUZZ_REPRO_ENV_V) ./$(FUZZ_BASE_NAME_V) < "$(FUZZ_INPUT_V)"

# logs/fuzz (corpus queue + crashes) is kept on purpose, delete it by hand
clean-fuzz: check-workspace check-fuzz-project
	rm -rf $(FUZZ_MODULE_DIR_V) $(FUZZ_BIN_V)
	rm -f ./$(FUZZ_BASE_NAME_V)
