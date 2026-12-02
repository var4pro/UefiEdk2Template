# ===========================================================================
# Main UEFI driver: config, paths, build, QEMU run, clean
# @all/build - builds UEFI app/driver trough edk2
# @copy - requires DISK_DIR_V, copy output .efi to DISK_DIR_V with BOOT_NAME_V name
# @run - requires DISK_DIR_V, runs qemu
# @clean - cleans UEFI app/driver folder, not whole pkg and .efi/.debug files
# ===========================================================================

PKG_DIR_V := $(notdir $(CURDIR))
TOOLCHAIN_V       := GCC
EXTRA_FLAGS_V     ?=

$(eval $(call gen-platform-vars,ROOT_,,RELEASE,.efi))
$(eval $(call gen-src-vars,ROOT_,))

override ARCH_V := X64
BOOT_NAME_V     := App.efi
BIOS_V          ?= $(firstword $(wildcard /usr/share/edk2/x64/OVMF_CODE.4m.fd /usr/share/OVMF/OVMF_CODE_4M.fd))

# paths
WORKSPACE_DIR_V ?=
DISK_DIR_V      ?=

ifneq ($(strip $(WORKSPACE_DIR_V)),)
override WORKSPACE_DIR_V := $(call expand-path,$(WORKSPACE_DIR_V))
endif
ifneq ($(strip $(DISK_DIR_V)),)
override DISK_DIR_V := $(call expand-path,$(DISK_DIR_V))
endif
export EDK2_PATH_V := $(WORKSPACE_DIR_V)/edk2


CURRENT_GOALS_V := $(or $(MAKECMDGOALS),all)
# Goals that require WORKSPACE_DIR_V (and a valid .inf/.dsc) - #TODO: split this shit to mult files
WORKSPACE_GOALS_V := all build copy run clean deep-build deep-clean deep-format-check-all hook-check analyzer \
                     build-unit-test copy-unit-test run-unit-test clean-unit-test \
                     build-fuzz copy-fuzz run-fuzz repro-fuzz clean-fuzz
# Goals that strictly require DISK_DIR_V (build and clean excluded)
DISK_GOALS_V := copy run

UART_LOG_V := $(CURDIR)/logs/uart.log

ifneq ($(call goal-in,$(WORKSPACE_GOALS_V)),)
$(call need,$(WORKSPACE_DIR_V),Variable WORKSPACE_DIR_V isn't set! Set it on invoking make)
$(call need,$(wildcard $(EDK2_PATH_V)/edksetup.sh),$(EDK2_PATH_V)/edksetup.sh not found: WORKSPACE_DIR_V must be the folder CONTAINING edk2/)
$(call check-project,$(CURDIR),$(ROOT_INF_FILES_V),$(ROOT_DSC_FILES_V),$(ROOT_BASE_NAME_V),$(ROOT_PLATFORM_NAME_V),$(ROOT_OUTPUT_DIRECTORY_V))
endif
ifneq ($(call goal-in,$(DISK_GOALS_V)),)
$(call need,$(DISK_DIR_V),Variable DISK_DIR_V isn't set! Set it on invoking make)
endif

.PHONY: all build copy run clean

all: build
#build
build:
	@$(call edk2-build,$(ROOT_DSC_V),$(ROOT_TARGET_V),$(ROOT_MODULE_INF_V))

TARGET_EFI_V := $(DISK_DIR_V)/$(BOOT_NAME_V)
copy: build
	@if [ ! -f "$(ROOT_BIN_V)" ]; then \
        echo "[ERROR] $(ROOT_BIN_V) not found"; exit 1; \
    fi
	mkdir -p $(DISK_DIR_V)/EFI/BOOT
	cp -f "$(ROOT_BIN_V)" $(TARGET_EFI_V)

run: copy
	@mkdir -p "$(dir $(UART_LOG_V))"
	qemu-system-x86_64 \
        -drive if=pflash,format=raw,readonly=on,file=$(BIOS_V) \
        -drive format=raw,file=fat:rw:$(DISK_DIR_V) \
        -net none \
		-serial file:$(UART_LOG_V)

#clean
clean:
	rm -rf $(ROOT_MODULE_DIR_V) $(ROOT_BIN_V) $(ROOT_BUILD_OUT_V)/$(ROOT_BASE_NAME_V).debug
	rm -f compile_flags.txt
