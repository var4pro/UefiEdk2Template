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
ifneq ($(strip $(BIOS_V)),)
override BIOS_V := $(call expand-path,$(BIOS_V))
endif
export EDK2_PATH_V := $(WORKSPACE_DIR_V)/edk2

UART_LOG_V := $(CURDIR)/logs/uart.log

.PHONY: all build copy run clean

all: build
#build
build: check-workspace check-root-project
	@$(call edk2-build,$(ROOT_DSC_V),$(ROOT_TARGET_V),$(ROOT_MODULE_INF_V))

TARGET_EFI_V := $(DISK_DIR_V)/$(BOOT_NAME_V)
copy: check-disk build
	@if [ ! -f "$(ROOT_BIN_V)" ]; then \
        echo "[ERROR] $(ROOT_BIN_V) not found"; exit 1; \
    fi
	mkdir -p $(DISK_DIR_V)/EFI/BOOT
	cp -f "$(ROOT_BIN_V)" $(TARGET_EFI_V)

run: check-run copy
	@mkdir -p "$(dir $(UART_LOG_V))"
	qemu-system-x86_64 \
        -drive if=pflash,format=raw,readonly=on,file=$(BIOS_V) \
        -drive format=raw,file=fat:rw:$(DISK_DIR_V) \
        -net none \
		-serial file:$(UART_LOG_V)

#clean
clean: check-workspace check-root-project
	rm -rf $(ROOT_MODULE_DIR_V) $(ROOT_BIN_V) $(ROOT_BUILD_OUT_V)/$(ROOT_BASE_NAME_V).debug
	rm -f compile_flags.txt