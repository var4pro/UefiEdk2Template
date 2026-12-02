# ===========================================================================
# CROSS-CUTTING CHECKS (need the variables of all three platforms)
# ===========================================================================

# Tools: checked up front, not after a long build
ifneq ($(call goal-in,run),)
$(call need-cmd,qemu-system-x86_64,install qemu)
$(call need,$(wildcard $(BIOS_V)),OVMF firmware not found ('$(BIOS_V)'): install edk2-ovmf or set BIOS_V)
endif
ifneq ($(call goal-in,tidy deep-build hook-check deep-format-check-all),)
$(call need-cmd,clang-tidy,install clang)
$(call need-cmd,cmake,install cmake)
endif
ifneq ($(call goal-in,format-do deep-format-check-all),)
$(call need-cmd,clang-format,install clang)
endif
ifneq ($(call goal-in,generate-flags init),)
$(call need-cmd,envsubst,install gettext)
endif
ifneq ($(call goal-in,init),)
$(call need-cmd,uuidgen,install util-linux or uuid-runtime)
endif
ifneq ($(call goal-in,analyzer),)
$(call need-cmd,gcc,install gcc)
endif
