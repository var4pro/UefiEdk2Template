# ===========================================================================
# Main UEFI driver: config, paths, build, QEMU run, clean
# ===========================================================================

ROOT_C_FILES_V   := $(shell find src -type f -name "*.c" 2>/dev/null)
ROOT_H_FILES_V   := $(shell find include -type f -name "*.h" 2>/dev/null)
ROOT_SRC_FILES_V := $(ROOT_C_FILES_V) $(ROOT_H_FILES_V)

# ---------------------------------------------------------------------------
# Auto-detected project info (from the first .inf / .dsc in the project root)
# ---------------------------------------------------------------------------
# This folder's name, as seen through PACKAGES_PATH (which contains the parent dir)
PKG_DIR_V := $(notdir $(CURDIR))

# sort => deterministic "first" file (wildcard order isn't guaranteed)
INF_FILES_V     := $(sort $(wildcard $(CURDIR)/*.inf))
DSC_FILES_V     := $(sort $(wildcard $(CURDIR)/*.dsc))
ROOT_INF_FILE_V := $(firstword $(INF_FILES_V))
ROOT_DSC_FILE_V := $(firstword $(DSC_FILES_V))

BASE_NAME_V        := $(call get-define,$(ROOT_INF_FILE_V),BASE_NAME)
PLATFORM_NAME_V    := $(call get-define,$(ROOT_DSC_FILE_V),PLATFORM_NAME)
OUTPUT_DIRECTORY_V := $(call get-define,$(ROOT_DSC_FILE_V),OUTPUT_DIRECTORY) # Must be a literal path in the DSC (no $(...) macros), make can't expand those

override ARCH_V := X64
BOOT_NAME_V     := App.efi
BIOS_V          ?= $(firstword $(wildcard /usr/share/edk2/x64/OVMF_CODE.4m.fd /usr/share/OVMF/OVMF_CODE_4M.fd))

# Passed to edk2-build: .dsc relative to PACKAGES_PATH, .inf relative to this folder
DSC_V             := $(PKG_DIR_V)/$(notdir $(ROOT_DSC_FILE_V))
ROOT_MODULE_INF_V := $(notdir $(ROOT_INF_FILE_V))
TARGET_V          ?= RELEASE
TOOLCHAIN_V       := GCC
EXTRA_FLAGS_V     ?=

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

# EDK2 output layout:
#   <OUTPUT_DIRECTORY>/<TARGET>_<TOOLCHAIN>/<ARCH>/                             final binaries (named after BASE_NAME)
#   <OUTPUT_DIRECTORY>/<TARGET>_<TOOLCHAIN>/<ARCH>/<PKG_DIR>/<inf without .inf> module intermediates (named after the .inf file)
BUILD_OUT_V       = $(call abs-out-dir,$(OUTPUT_DIRECTORY_V))/$(TARGET_V)_$(TOOLCHAIN_V)/$(ARCH_V)
ROOT_MODULE_DIR_V = $(BUILD_OUT_V)/$(PKG_DIR_V)/$(basename $(ROOT_MODULE_INF_V))
ROOT_EFI_V        = $(BUILD_OUT_V)/$(BASE_NAME_V).efi

CURRENT_GOALS_V := $(or $(MAKECMDGOALS),all)
# Goals that require WORKSPACE_DIR_V (and a valid .inf/.dsc)
WORKSPACE_GOALS_V := all build copy run clean deep-build deep-clean deep-format-check-all hook-check analyzer \
                     build-unit-test copy-unit-test run-unit-test clean-unit-test \
                     build-fuzz copy-fuzz run-fuzz repro-fuzz clean-fuzz
# Goals that strictly require DISK_DIR_V (build and clean excluded)
DISK_GOALS_V := copy run

ifneq ($(call goal-in,$(WORKSPACE_GOALS_V)),)
$(call need,$(WORKSPACE_DIR_V),Variable WORKSPACE_DIR_V isn't set! Set it on invoking make)
$(call need,$(wildcard $(EDK2_PATH_V)/edksetup.sh),$(EDK2_PATH_V)/edksetup.sh not found: WORKSPACE_DIR_V must be the folder CONTAINING edk2/)
$(call check-project,$(CURDIR),$(INF_FILES_V),$(DSC_FILES_V),$(BASE_NAME_V),$(PLATFORM_NAME_V),$(OUTPUT_DIRECTORY_V))
endif
ifneq ($(call goal-in,$(DISK_GOALS_V)),)
$(call need,$(DISK_DIR_V),Variable DISK_DIR_V isn't set! Set it on invoking make)
endif

.PHONY: all build copy run clean

all: build
#build
build:
	@$(call edk2-build,$(DSC_V),$(TARGET_V),$(ROOT_MODULE_INF_V))

TARGET_EFI_V := $(DISK_DIR_V)/$(BOOT_NAME_V)
copy: build
	@if [ ! -f "$(ROOT_EFI_V)" ]; then \
        echo "[ERROR] $(ROOT_EFI_V) not found"; exit 1; \
    fi
	mkdir -p $(DISK_DIR_V)/EFI/BOOT
	cp -f "$(ROOT_EFI_V)" $(TARGET_EFI_V)

UART_LOG_V := $(CURDIR)/logs/uart.log
run: copy
	qemu-system-x86_64 \
        -drive if=pflash,format=raw,readonly=on,file=$(BIOS_V) \
        -drive format=raw,file=fat:rw:$(DISK_DIR_V) \
        -net none \
		-serial file:$(UART_LOG_V)

#clean
clean:
	rm -rf $(ROOT_MODULE_DIR_V) $(ROOT_EFI_V) $(BUILD_OUT_V)/$(BASE_NAME_V).debug
	rm -f compile_flags.txt
