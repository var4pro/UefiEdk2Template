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

# $(call distinct,<a>,<b>)                     error if two platforms share an OUTPUT_DIRECTORY
distinct = $(if $(and $(strip $(1)),$(filter $(1),$(2))),$(error [ERROR] OUTPUT_DIRECTORY '$(1)' is used by two platforms: it must be unique per platform))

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
