# Makefile for Crenshaw "Let's Build a Compiler" project
#
# Targets:
#   all     - build v1 (7 programs) and v2 (tiny2)
#   v1      - build just the 7 v1 programs
#   v2      - build just v2's tiny2
#   test    - build everything and run all test suites
#   clean   - remove compiled artifacts (keep sources, tests, .expected)

FPC      := fpc
FPCFLAGS := -Mfpc -v0

ROOT   := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
V2DIR  := $(ROOT)/v2

V1_PROGS := cradle expression interpreter control boolean kiss tiny
V1_BINS  := $(addprefix $(ROOT)/,$(V1_PROGS))

V2_BIN   := $(V2DIR)/tiny2
V2_UNITS := $(V2DIR)/tinytypes.pas \
            $(V2DIR)/scanner.pas \
            $(V2DIR)/symtab.pas \
            $(V2DIR)/codegen.pas \
            $(V2DIR)/vm.pas

.PHONY: all v1 v2 test clean

all: v1 v2

v1: $(V1_BINS)

v2: $(V2_BIN)

# Each v1 program compiles from <name>.pas in the project root.
$(ROOT)/cradle: $(ROOT)/cradle.pas
	cd $(ROOT) && $(FPC) $(FPCFLAGS) cradle.pas

$(ROOT)/expression: $(ROOT)/expression.pas
	cd $(ROOT) && $(FPC) $(FPCFLAGS) expression.pas

$(ROOT)/interpreter: $(ROOT)/interpreter.pas
	cd $(ROOT) && $(FPC) $(FPCFLAGS) interpreter.pas

$(ROOT)/control: $(ROOT)/control.pas
	cd $(ROOT) && $(FPC) $(FPCFLAGS) control.pas

# boolean.pas: source program name is Boolean_, but fpc writes binary "boolean".
$(ROOT)/boolean: $(ROOT)/boolean.pas
	cd $(ROOT) && $(FPC) $(FPCFLAGS) boolean.pas

$(ROOT)/kiss: $(ROOT)/kiss.pas
	cd $(ROOT) && $(FPC) $(FPCFLAGS) kiss.pas

$(ROOT)/tiny: $(ROOT)/tiny.pas
	cd $(ROOT) && $(FPC) $(FPCFLAGS) tiny.pas

# v2: fpc auto-compiles the units when building tiny2.pas.
$(V2_BIN): $(V2DIR)/tiny2.pas $(V2_UNITS)
	cd $(V2DIR) && $(FPC) $(FPCFLAGS) tiny2.pas

test: all
	@echo "=========================================="
	@echo "Running test suites"
	@echo "=========================================="
	@set -e; \
	fail=0; \
	echo; echo "--- v1 verify.sh ---"; \
	if bash $(ROOT)/verify.sh; then echo "v1 verify.sh: PASS"; else echo "v1 verify.sh: FAIL"; fail=1; fi; \
	echo; echo "--- v2 verify.sh ---"; \
	if bash $(V2DIR)/verify.sh; then echo "v2 verify.sh: PASS"; else echo "v2 verify.sh: FAIL"; fail=1; fi; \
	echo; echo "--- v2 stress/run.sh ---"; \
	if bash $(V2DIR)/stress/run.sh; then echo "v2 stress: PASS"; else echo "v2 stress: FAIL"; fail=1; fi; \
	echo; echo "--- v2 adversarial ---"; \
	if bash $(ROOT)/test-adversarial.sh; then echo "v2 adversarial: PASS"; else echo "v2 adversarial: FAIL"; fail=1; fi; \
	echo; \
	if [ $$fail -eq 0 ]; then \
	    echo "ALL SUITES PASSED"; \
	    exit 0; \
	else \
	    echo "ONE OR MORE SUITES FAILED"; \
	    exit 1; \
	fi

clean:
	@echo "Cleaning build artifacts..."
	@for b in $(V1_PROGS); do rm -f $(ROOT)/$$b; done
	@rm -f $(ROOT)/*.o $(ROOT)/*.ppu $(ROOT)/*.a $(ROOT)/*.rsj
	@rm -f $(V2_BIN)
	@rm -f $(V2DIR)/*.o $(V2DIR)/*.ppu $(V2DIR)/*.a $(V2DIR)/*.rsj
	@echo "Clean done."
