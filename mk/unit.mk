# ===========================================================================
# UNIT HOST-BASED TESTS
# @build-unit-test - builds host-based unit test trough edk2
# @copy-unit-test - @build-unit-test AND copy bin file to the root project
# @run-unit-test - @copy-unit-test AND runs bin
# @clean-unit-test - cleans host-based unit test folder, not whole pkg and binary in build and root folders
# ===========================================================================
UNIT_TEST_DIR_V              := tests/unit
$(eval $(call gen-platform-vars,UNIT_TEST_,$(UNIT_TEST_DIR_V),NOOPT))
$(eval $(call gen-src-vars,UNIT_TEST_,$(UNIT_TEST_DIR_V)))

.PHONY: build-unit-test copy-unit-test run-unit-test clean-unit-test

build-unit-test: check-workspace check-unit-project
	@$(call edk2-build,$(UNIT_TEST_DSC_V),$(UNIT_TEST_TARGET_V),$(UNIT_TEST_MODULE_INF_V))

copy-unit-test: build-unit-test
	@if [ ! -f "$(UNIT_TEST_BIN_V)" ]; then \
        echo "[ERROR] $(UNIT_TEST_BIN_V) not found"; exit 1; \
    fi
	cp -f "$(UNIT_TEST_BIN_V)" ./$(UNIT_TEST_BASE_NAME_V)

run-unit-test: copy-unit-test
	ASAN_OPTIONS=detect_leaks=0 UBSAN_OPTIONS=print_stacktrace=1 ./$(UNIT_TEST_BASE_NAME_V)

clean-unit-test: check-workspace check-unit-project
	rm -rf $(UNIT_TEST_MODULE_DIR_V) $(UNIT_TEST_BIN_V)
	rm -f ./$(UNIT_TEST_BASE_NAME_V)
