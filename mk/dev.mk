# ===========================================================================
# Dev tooling, formatting, linting, aggregate targets & project setup
# @generate-flags - removes compile_flags.txt at root dir and generate new ones with envsubst
# @tidy - depends on compile_flags.txt: builds custom plugin and then run clang-tidy on uefi code
# @format-do - runs clang-format on root,unit and fuzzing .c/.h files, also invokes makefile clang-tidy plugin "format-do"
# @deep-build - builds root,unit and fuzzing, also invokes makefile clang-tidy plugin "build"
# @deep-clean invokes unnecessary clean for root,unit and fuzzing,then removes output dir for root,unit and fuzzing, also invokes makefile clang-tidy plugin "clean"
# @deep-format-check-all: format-do hook-check
# @hook-check: deep-clean deep-build tidy, also invokes makefile clang-tidy plugin "hook-check"
# @print-VAR_V - prints var value
# @init - changes git hooks path, add template as a remote url, invokes changing name on TEMPLATE_NEW_NAME_V 
# ===========================================================================

.PHONY: generate-flags tidy format-do deep-build deep-clean deep-format-check-all hook-check init

generate-flags:
	@rm -f compile_flags.txt
	@$(MAKE) compile_flags.txt

compile_flags.txt: compile_flags.txt.in
	@if [ -z "$(strip $(WORKSPACE_DIR_V))" ]; then \
        echo "[ERROR] WORKSPACE_DIR_V is not set! Please set it before running."; \
        exit 1; \
    fi
	@echo "Generating compile_flags.txt..."
	@envsubst '$$EDK2_PATH_V' < $< > $@

#tidy
tidy: compile_flags.txt
	$(MAKE) -C tools/clang-tidy-uefi build
	clang-tidy --warnings-as-errors='*' --load=tools/clang-tidy-uefi/build/libUefiTidyModule.so $(ROOT_C_FILES_V)

#for normal and unit testing and fuzzing
#format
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

#Checking everything
deep-format-check-all: format-do hook-check #manually invoke this

#TODO: add analyzer AND fuzzing
hook-check: deep-clean deep-build tidy #auto invoking
	$(MAKE) -C tools/clang-tidy-uefi hook-check WORKSPACE_DIR_V=$(WORKSPACE_DIR_V)

#tools
print-%:
	@echo '$* = $($*)  (origin: $(origin $*))'

TEMPLATE_URL_V := https://github.com/var4pro/UefiEdk2Template.git
TEMPLATE_NEW_NAME_V ?= UefiEdk2Template
REPLACE_SCRIPT_PATH_V=./tools/replace-script.sh
init: generate-flags
	git config core.hooksPath .githooks
	-@git remote add template $(TEMPLATE_URL_V) 2>/dev/null
	@bash $(REPLACE_SCRIPT_PATH_V) "$(TEMPLATE_NEW_NAME_V)"
