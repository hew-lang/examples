# Build all Hew language examples.
#
# Usage:
#   make                         - install locked packages and build runnable examples
#   make help                    - show usage and variables
#   make check HEW_BIN=/path/hew - codegen-check every tracked .hew file
#   make test                    - run the tests in tests/
#   make actors                  - build one category
#   make build/actors/counter    - build one example
#   make checkout                - build the C program that calls Hew

HEW ?= hew
HEW_BIN ?= $(HEW)
HEW_RUN = env -u HEW_ECOSYSTEM_DIR "$(HEW_BIN)"
CHECK_SOURCES ?=
TEST_PATH ?= tests/
# A release keeps the runtime archive beside the compiler's directory.
HEW_LIB ?= $(dir $(realpath $(shell command -v "$(HEW_BIN)")))../lib/libhew.a

.DEFAULT_GOAL := all

.SECONDEXPANSION:

CATEGORIES := actors algorithms applications data-structures getting-started \
              kv-store language machines md-renderer microgpt networking \
              ray-tracer supervision
SOURCES := $(shell git ls-files '*.hew' | sort)
TEST_SOURCES := $(filter tests/%,$(SOURCES))
# These have no `main`: other examples import them, or a C program links them.
LIBRARY_SOURCES := embedding/shipping.hew \
                   apps/rolling_upgrade/orders_v1.hew \
                   apps/rolling_upgrade/orders_v2.hew
RUNNABLE_SOURCES := $(filter-out $(TEST_SOURCES) $(LIBRARY_SOURCES),$(SOURCES))
BINARIES := $(patsubst %.hew,build/%,$(RUNNABLE_SOURCES))

.PHONY: all help clean run test test-bootstrap check lint packages job-service test-job-service checkout test-checkout test-rolling-upgrade FORCE $(CATEGORIES)

define HELP_TEXT
Hew examples

USAGE
  make [TARGET] [VARIABLE=value ...]

TARGETS
  all                 Build every runnable example into build/ (default).
  CATEGORY            Build one category by directory name, e.g.
                      "make actors". See CATEGORIES below.
  build/PATH          Build one example, e.g. build/actors/counter.
  run                 Build everything, then run each example in turn.
  test                Run the tests in tests/, which import the examples
                      and check their functions. Run one file with
                      "make test TEST_PATH=tests/NAME_test.hew".
  job-service         Build the durable local HTTP job service.
  test-job-service    Exercise HTTP, SQLite, restart and process cleanup.
  checkout            Build the C program that calls embedding/shipping.hew.
  test-checkout       Build it, run it and compare the prices it prints.
  test-rolling-upgrade
                      Replace a running order service with its next version.
  check               Compile-check every .hew file without linking.
                      Use CHECK_SOURCES=applications to select a directory.
  lint                Check formatting with "hew fmt" and run shellcheck.
  packages            Fetch and install the ecosystem packages that
                      applications/ depends on.
  clean               Remove build/.
  help                Show this help.

VARIABLES
  HEW=hew             Hew compiler to use, matching the release named in
                      README.md. Found on PATH by default.
  HEW_BIN=$$(HEW)      Same, as an explicit path: HEW_BIN=/opt/hew/bin/hew
  HEW_LIB             Hew runtime archive that "make checkout" links into the
                      C program. Default: lib/libhew.a of the same release.
  HEW_ECOSYSTEM_DIR   Use a local checkout of the hew-lang/ecosystem
                      repository as the source for .hew/ecosystem. The checkout
                      is never modified; working-tree source is copied.
  CHECK_SOURCES       Optional tracked paths to check (default: all).

CATEGORIES
@CATEGORIES@

EXAMPLES
  make                            Build everything.
  make actors                     Build only the actor examples.
  make build/actors/counter       Build one example.
  ./build/actors/counter          Run it.
  make check HEW_BIN=~/hew/hew    Check with a specific compiler.

NOTES
  blog_cms, csv_pg_stats, image_batch and sqlite_demo in applications/
  need ecosystem source packages. Bootstrap prepares a virtual workspace
  with .hew/ecosystem and applications, then installs its locked source
  members. git, rsync, a Rust toolchain and pkg-config are required.
  image_batch also needs ImageMagick (MagickWand).
endef
export HELP_TEXT

help:
	@printf '%s\n' "$$HELP_TEXT" | while IFS= read -r line; do \
		if [ "$$line" = "@CATEGORIES@" ]; then \
			echo "$(CATEGORIES)" | fold -s -w 68 | sed 's/^/  /; s/ *$$//'; \
		else printf '%s\n' "$$line"; fi; \
	done

all: packages $(BINARIES)
	@echo "Built $(words $(BINARIES)) runnable examples."

packages:
	@HEW_BIN="$(HEW_BIN)" HEW_ECOSYSTEM_DIR="$(HEW_ECOSYSTEM_DIR)" scripts/bootstrap-packages.sh
	@cd apps/job_service && $(HEW_RUN) pkg install --locked

build/applications/blog_cms build/applications/sqlite_demo build/applications/csv_pg_stats build/applications/image_batch: | packages

job-service: build/apps/job_service/main

build/apps/job_service/main: apps/job_service/main.hew machines/job_pipeline.hew | packages

test-job-service: job-service
	@python3 apps/job_service/test_service.py build/apps/job_service/main

checkout: build/embedding/checkout

build/embedding/checkout: embedding/checkout.c embedding/shipping.hew build/.compiler
	@mkdir -p $(dir $@)
	@$(HEW_RUN) build embedding/shipping.hew --emit-obj -o build/embedding/shipping.o
	@$(CC) -Wall -Wextra -Werror embedding/checkout.c build/embedding/shipping.o "$(HEW_LIB)" \
		-lpthread -lm $(if $(filter Linux,$(shell uname -s)),-ldl) -o $@

test-checkout: checkout
	@./build/embedding/checkout | diff embedding/checkout.expected -
	@echo "The C program printed the expected prices."

test-rolling-upgrade: $(addprefix build/apps/rolling_upgrade/,server_v1 server_v2 shop)
	@HEW_BIN="$(HEW_BIN)" apps/rolling_upgrade/test_upgrade.sh build/apps/rolling_upgrade

# Rebuild programs after a compiler change: each links that release's runtime.
$(BINARIES): build/.compiler

build/.compiler: FORCE
	@mkdir -p build
	@$(HEW_RUN) --version > $@.new
	@if cmp -s $@.new $@; then true; else cp $@.new $@; fi

build/%: %.hew
	@mkdir -p $(dir $@)
	@printf "  %-45s" "$<"
	@$(HEW_RUN) build "$<" -o "$@"
	@echo "ok"

clean:
	rm -rf build/

run: all
	@for bin in $(BINARIES); do \
		echo "=== $$bin ==="; \
		./$$bin; \
		echo ""; \
	done

check: packages
	@HEW_BIN="$(HEW_BIN)" scripts/check-all.sh $(CHECK_SOURCES)

lint:
	@$(HEW_RUN) fmt --check $(SOURCES)
	@shellcheck scripts/*.sh apps/rolling_upgrade/*.sh

test: test-bootstrap
	@$(HEW_RUN) test $(TEST_PATH)

test-bootstrap:
	@bash scripts/test-bootstrap.sh

$(CATEGORIES): $$(filter build/$$@/%,$$(BINARIES))
	@echo "Built $@ examples."

# What CI runs. Run it before pushing.
.PHONY: preflight
preflight: check test test-job-service test-checkout test-rolling-upgrade
