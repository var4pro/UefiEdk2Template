# ===========================================================================
# Prerequisite checks (internal: only needed when developing the template)
# ===========================================================================
# Selective checks only: dangerous vars, cryptic errors, and fail-fast before slow builds.
# Put check-* first in a target's prerequisite list; with .NOTPARALLEL this
# fails fast before expensive prerequisites (like build or build-fuzz) run.

.PHONY: check-workspace check-disk check-root-project check-run \
        check-unit-project check-analyzer \
        check-fuzz-project check-fuzz-cc check-fuzz-run check-fuzz-repro

check-workspace:
	@$(call need,$(WORKSPACE_DIR_V),Variable WORKSPACE_DIR_V isn't set! Set it on invoking make)
	@$(call need,$(wildcard $(EDK2_PATH_V)/edksetup.sh),$(EDK2_PATH_V)/edksetup.sh not found: WORKSPACE_DIR_V must be the folder CONTAINING edk2/)

check-disk:
	@$(call need,$(DISK_DIR_V),Variable DISK_DIR_V isn't set! Set it on invoking make)

check-root-project:
	@$(call check-project,$(CURDIR),$(ROOT_INF_FILES_V),$(ROOT_DSC_FILES_V),$(ROOT_BASE_NAME_V),$(ROOT_PLATFORM_NAME_V),$(ROOT_OUTPUT_DIRECTORY_V))

check-run:
	@$(call need-cmd,qemu-system-x86_64,install qemu)
	@$(call need,$(wildcard $(BIOS_V)),OVMF firmware not found ('$(BIOS_V)'): install edk2-ovmf or set BIOS_V)

check-unit-project:
	@$(call check-project,$(UNIT_TEST_DIR_V),$(UNIT_TEST_INF_FILES_V),$(UNIT_TEST_DSC_FILES_V),$(UNIT_TEST_BASE_NAME_V),$(UNIT_TEST_PLATFORM_NAME_V),$(UNIT_TEST_OUTPUT_DIRECTORY_V))

check-analyzer:
	@$(if $(filter NOOPT,$(ROOT_TARGET_V)),$(error [ERROR] analyzer needs LTO objects: use ROOT_TARGET_V=DEBUG or RELEASE))

check-fuzz-project:
	@$(call check-project,$(FUZZ_DIR_V),$(FUZZ_INF_FILES_V),$(FUZZ_DSC_FILES_V),$(FUZZ_BASE_NAME_V),$(FUZZ_PLATFORM_NAME_V),$(FUZZ_OUTPUT_DIRECTORY_V))

check-fuzz-cc:
	@$(call need-cmd,$(FUZZ_CC_V),install AFL++ or set FUZZ_CC_V)

check-fuzz-run:
	@$(call need-cmd,$(FUZZ_AFL_FUZZ_V),install AFL++ or set FUZZ_AFL_FUZZ_V)
	@[ -n "$$(ls -A $(FUZZ_CORPUS_V) 2>/dev/null)" ] || { echo "[ERROR] No seed inputs in $(FUZZ_CORPUS_V)"; exit 1; }

check-fuzz-repro:
	@$(call need,$(strip $(FUZZ_INPUT_V)),Set FUZZ_INPUT_V=<file> (for example one from logs/fuzz/default/crashes))
	@[ -f "$(FUZZ_INPUT_V)" ] || { echo "[ERROR] FUZZ_INPUT_V='$(FUZZ_INPUT_V)' not found"; exit 1; }
