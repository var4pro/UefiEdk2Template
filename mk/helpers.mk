# ===========================================================================
# Helpers
# ===========================================================================

# $(call get-define,<file>,<KEY>) -> value of the first "KEY = value" line.
get-define = $(strip $(if $(1),$(shell sed -n -E 's/^[[:space:]]*$(2)[[:space:]]*=[[:space:]]*([^[:space:]]+).*/\1/p' '$(1)' | head -n 1)))

# $(call abs-out-dir,<OUTPUT_DIRECTORY>) -> absolute path.
# OUTPUT_DIRECTORY is relative to the EDK2 WORKSPACE (= edk2/) unless it's absolute.
# Never build a path from an empty OUTPUT_DIRECTORY
#    (otherwise "$(EDK2_PATH_V)/" + rm -rf = the whole edk2 folder)
abs-out-dir = $(if $(strip $(1)),$(if $(filter /%,$(1)),$(1),$(EDK2_PATH_V)/$(1)),$(error [ERROR] Empty OUTPUT_DIRECTORY - refusing to build an output path))

# $(call edk2-build,<dsc relative to PACKAGES_PATH>,<TARGET>,<inf relative to project root>)
# Passes PKG_DIR and MODULE_INF to the DSC, so [Components] is: $(PKG_DIR)/$(MODULE_INF)
# WORKSPACE is pinned so a WORKSPACE exported in your shell can't move Build/.
edk2-build = cd $(EDK2_PATH_V) && \
    export WORKSPACE="$$PWD" && \
    export PACKAGES_PATH="$$PWD:$(abspath $(CURDIR)/..)" && \
    export EDK_TOOLS_PATH="$$PWD/BaseTools" && \
    source edksetup.sh && \
    build -n 0 -a $(ARCH_V) -t $(TOOLCHAIN_V) -p $(1) -b $(2) \
          -D PKG_DIR=$(PKG_DIR_V) -D MODULE_INF=$(3) $(EXTRA_FLAGS_V)

# $(call expand-path,<path>) -> absolute path with a leading ~ expanded
# (zsh/fish pass VAR=~/x to make literally, and make's abspath doesn't expand ~) - USED FROM CLI INVOKE
expand-path = $(abspath $(patsubst ~/%,$(HOME)/%,$(patsubst ~,$(HOME),$(strip $(1)))))

# Checks run while make reads this file, i.e. before any build starts.
# No commas inside messages: a comma starts the next argument of $(call).

# $(call need,<value>,<message>)               error if <value> is empty
need = $(if $(strip $(1)),,$(error [ERROR] $(2)))

# $(call need-cmd,<command>,<hint>)            error if <command> is not in PATH
need-cmd = $(call need,$(shell command -v $(1) 2>/dev/null),'$(1)' not found: $(2))

# $(call warn-if-many,<list>,<where>,<kind>)  warning if there is more than one file
warn-if-many = $(if $(word 2,$(1)),$(warning [WARN] Multiple $(3) files in $(2): using $(notdir $(firstword $(1)))))

# $(call goal-in,<goals>)                      non-empty if one of the goals was requested
goal-in = $(filter $(1),$(CURRENT_GOALS_V))

# $(call check-project,<dir>,<inf list>,<dsc list>,<BASE_NAME>,<PLATFORM_NAME>,<OUTPUT_DIRECTORY>)
# One check for the root, tests/unit and tests/fuzz. Order: files first, then values read from them.
check-project = \
    $(call need,$(2),No .inf file found in $(1)) \
    $(call need,$(3),No .dsc file found in $(1)) \
    $(call need,$(4),BASE_NAME not found in $(firstword $(2))) \
    $(call need,$(5),PLATFORM_NAME not found in $(firstword $(3))) \
    $(call need,$(6),OUTPUT_DIRECTORY not found in $(firstword $(3))) \
    $(call warn-if-many,$(2),$(1),.inf) \
    $(call warn-if-many,$(3),$(1),.dsc)

# $(eval $(call gen-platform-vars,<PREFIX>,<dir>,<default-target>,<bin-ext>))
# Defines the standard EDK2 platform variables for a platform in <dir> (empty = project root):
#   <P>INF_FILES_V - all .inf files in provided dir, <P>DSC_FILES_V - all .dsc files in provided dir, <P>INF_FILE_V - first .inf in INF_FILES_V, <P>DSC_FILE_V - first .dsc in DSC_FILES_V,
#   <P>BASE_NAME_V - from .dsc, <P>PLATFORM_NAME_V - from .dsc, <P>OUTPUT_DIRECTORY_V - from .dsc, <P>TARGET_V,
#   <P>DSC_V, <P>MODULE_INF_V, <P>BUILD_OUT_V, <P>MODULE_DIR_V, <P>BIN_V
# EDK2 output layout:
#   <OUTPUT_DIRECTORY>/<TARGET>_<TOOLCHAIN>/<ARCH>/                             final binaries (named after BASE_NAME)
#   <OUTPUT_DIRECTORY>/<TARGET>_<TOOLCHAIN>/<ARCH>/<PKG_DIR>/<inf without .inf> module intermediates (named after the .inf file)
# Note: OUTPUT_DIRECTORY must be a literal path in the .dsc (no $(...) macros); make can't expand those.
define gen-platform-vars
$(strip $(1))INF_FILES_V        := $$(sort $$(wildcard $$(CURDIR)/$(if $(strip $(2)),$(strip $(2))/)*.inf))
$(strip $(1))DSC_FILES_V        := $$(sort $$(wildcard $$(CURDIR)/$(if $(strip $(2)),$(strip $(2))/)*.dsc))
$(strip $(1))INF_FILE_V         := $$(firstword $$($(strip $(1))INF_FILES_V))
$(strip $(1))DSC_FILE_V         := $$(firstword $$($(strip $(1))DSC_FILES_V))
$(strip $(1))BASE_NAME_V        := $$(call get-define,$$($(strip $(1))INF_FILE_V),BASE_NAME)
$(strip $(1))PLATFORM_NAME_V    := $$(call get-define,$$($(strip $(1))DSC_FILE_V),PLATFORM_NAME)
$(strip $(1))OUTPUT_DIRECTORY_V := $$(call get-define,$$($(strip $(1))DSC_FILE_V),OUTPUT_DIRECTORY)
#pased to edk2-build
$(strip $(1))TARGET_V           ?= $(strip $(3))
$(strip $(1))DSC_V              := $$(PKG_DIR_V)/$(if $(strip $(2)),$(strip $(2))/)$$(notdir $$($(strip $(1))DSC_FILE_V))
$(strip $(1))MODULE_INF_V       := $(if $(strip $(2)),$(strip $(2))/)$$(notdir $$($(strip $(1))INF_FILE_V))
#output
$(strip $(1))BUILD_OUT_V         = $$(call abs-out-dir,$$($(strip $(1))OUTPUT_DIRECTORY_V))/$$($(strip $(1))TARGET_V)_$$(TOOLCHAIN_V)/$$(ARCH_V)
$(strip $(1))MODULE_DIR_V        = $$($(strip $(1))BUILD_OUT_V)/$$(PKG_DIR_V)/$$(basename $$($(strip $(1))MODULE_INF_V))
$(strip $(1))BIN_V               = $$($(strip $(1))BUILD_OUT_V)/$$($(strip $(1))BASE_NAME_V)$(strip $(4))
endef

# $(eval $(call gen-src-vars,<PREFIX>,<dir>))
# getting .c and .h files from provided dir with suffix
define gen-src-vars
$(strip $(1))C_FILES_V   := $$(shell find $(if $(strip $(2)),$(strip $(2))/)src -type f -name "*.c" 2>/dev/null)
$(strip $(1))H_FILES_V   := $$(shell find $(if $(strip $(2)),$(strip $(2))/)include -type f -name "*.h" 2>/dev/null)
$(strip $(1))SRC_FILES_V := $$($(strip $(1))C_FILES_V) $$($(strip $(1))H_FILES_V)
endef