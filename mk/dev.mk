# ===========================================================================
# Dev tooling, formatting, linting, aggregate targets & project setup
# @generate-flags - removes compile_flags.txt at project root and generates a new one with envsubst
# @tidy - ensures compile_flags.txt, builds custom plugin, and runs clang-tidy on UEFI code
# @format-do - runs clang-format on root, unit, and fuzz .c/.h files, and invokes plugin format-do
# @deep-build - @build, @build-unit-test, @build-fuzz, and builds custom clang-tidy plugin
# @deep-clean - @clean, @clean-unit-test, @clean-fuzz, removes all three output dirs, and cleans custom clang-tidy plugin
# @deep-format-check-all - @format-do AND @hook-check (manual full check)
# @hook-check - @deep-clean, @deep-build, @tidy, and invokes plugin hook-check (used by pre-commit hook)
# @print-VAR_V - prints a variable's value and origin
# @init - @generate-flags, configures git hooks path, adds template remote, and renames project to TEMPLATE_NEW_NAME_V
# ===========================================================================

.PHONY: generate-flags tidy format-do deep-build deep-clean deep-format-check-all hook-check init

generate-flags: check-workspace
	@rm -f compile_flags.txt
	@$(MAKE) compile_flags.txt

compile_flags.txt: compile_flags.txt.in | check-workspace
	@echo "Generating compile_flags.txt..."
	@envsubst '$$EDK2_PATH_V' < $< > $@

# tidy
tidy: compile_flags.txt
	$(MAKE) -C tools/clang-tidy-uefi build
	clang-tidy --warnings-as-errors='*' --load=tools/clang-tidy-uefi/build/libUefiTidyModule.so $(ROOT_C_FILES_V)

# format (driver, unit tests, and fuzzing)
FORMAT_FILES_V = $(ROOT_SRC_FILES_V) $(UNIT_TEST_SRC_FILES_V) $(FUZZ_SRC_FILES_V)
format-do:
	@echo "Formatting code with clang-format..."
	@if [ -n "$(FORMAT_FILES_V)" ]; then \
        clang-format -i $(FORMAT_FILES_V); \
        echo "Formatting done!"; \
    else \
        echo "No source files found to format."; \
    fi
	@$(MAKE) -C tools/clang-tidy-uefi format-do

deep-build: build build-unit-test build-fuzz
	$(MAKE) -C tools/clang-tidy-uefi build

deep-clean: clean clean-unit-test clean-fuzz
	rm -rf $(call abs-out-dir,$(ROOT_OUTPUT_DIRECTORY_V)) $(call abs-out-dir,$(UNIT_TEST_OUTPUT_DIRECTORY_V)) $(call abs-out-dir,$(FUZZ_OUTPUT_DIRECTORY_V))
	$(MAKE) -C tools/clang-tidy-uefi clean

# Checking everything
deep-format-check-all: format-do hook-check # manually invoked

# TODO: add analyzer AND fuzzing
hook-check: deep-clean deep-build tidy # auto-invoked by pre-commit hook
	$(MAKE) -C tools/clang-tidy-uefi hook-check WORKSPACE_DIR_V=$(WORKSPACE_DIR_V)

# tools
print-%:
	@echo '$* = $($*)  (origin: $(origin $*))'

TEMPLATE_URL_V := https://github.com/var4pro/UefiEdk2Template.git
TEMPLATE_NEW_NAME_V ?= UefiEdk2Template
REPLACE_SCRIPT_PATH_V=./tools/replace-script.sh
init: generate-flags
	git config core.hooksPath .githooks
	-@git remote add template $(TEMPLATE_URL_V) 2>/dev/null
	@bash $(REPLACE_SCRIPT_PATH_V) "$(TEMPLATE_NEW_NAME_V)"
