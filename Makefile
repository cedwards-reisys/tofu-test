.PHONY: help build build-versioned test test-fast shell fmt lint checkov unit policy integration snapshot update-snapshot new-module clean

# Image tag strategy lives in VERSION + scripts/build-tags.sh.
# The :local tag is always produced for convenience.
IMAGE := tofu-test:local
BUILD_TAGS := $(shell scripts/build-tags.sh)
DOCKER_RUN := docker run --rm -v $(CURDIR):/work

# Ensure the image exists before running anything. If not, print guidance.
define REQUIRE_IMAGE
	@docker image inspect $(IMAGE) >/dev/null 2>&1 || { \
	  echo "error: image $(IMAGE) not found. Run 'make build' first."; exit 1; \
	}
endef

help:
	@echo "Common targets:"
	@echo "  build           build the image (tags from VERSION + :local + :stable-sN)"
	@echo "  test            build + run full pipeline"
	@echo "  test-fast       run full pipeline against already-built image"
	@echo "  shell           interactive shell in the container"
	@echo "  fmt             run tofu fmt -recursive (writes files)"
	@echo "  lint            tflint only"
	@echo "  checkov         checkov (HCL + plan)"
	@echo "  unit            unit tests only"
	@echo "  policy          conftest + checkov-plan + moto-coverage"
	@echo "  integration     apply tests against moto"
	@echo "  snapshot        plan snapshot diff"
	@echo "  update-snapshot re-baseline the snapshot"
	@echo "  new-module NAME=foo   scaffold a new module"
	@echo "  clean           remove local .terraform/ and temp artifacts"

build:
	docker buildx build $(BUILD_TAGS) --load .

test: build test-fast

test-fast:
	$(REQUIRE_IMAGE)
	$(DOCKER_RUN) $(IMAGE) run-tests

shell:
	$(REQUIRE_IMAGE)
	docker run --rm -it -v $(CURDIR):/work $(IMAGE) bash

fmt:
	$(REQUIRE_IMAGE)
	$(DOCKER_RUN) $(IMAGE) tofu fmt -recursive

lint:
	$(REQUIRE_IMAGE)
	$(DOCKER_RUN) -e SKIP_FMT=1 -e SKIP_VALIDATE=1 -e SKIP_CHECKOV=1 -e SKIP_UNIT=1 -e SKIP_POLICY=1 -e SKIP_MOTO_COVERAGE=1 -e SKIP_INTEGRATION=1 -e SKIP_SNAPSHOT=1 $(IMAGE) run-tests

checkov:
	$(REQUIRE_IMAGE)
	$(DOCKER_RUN) -e SKIP_LINT=1 -e SKIP_UNIT=1 -e SKIP_INTEGRATION=1 -e SKIP_SNAPSHOT=1 -e SKIP_MOTO_COVERAGE=1 $(IMAGE) run-tests

unit:
	$(REQUIRE_IMAGE)
	$(DOCKER_RUN) -e SKIP_LINT=1 -e SKIP_CHECKOV=1 -e SKIP_POLICY=1 -e SKIP_MOTO_COVERAGE=1 -e SKIP_INTEGRATION=1 -e SKIP_SNAPSHOT=1 $(IMAGE) run-tests

policy:
	$(REQUIRE_IMAGE)
	$(DOCKER_RUN) -e SKIP_LINT=1 -e SKIP_CHECKOV=1 -e SKIP_UNIT=1 -e SKIP_INTEGRATION=1 -e SKIP_SNAPSHOT=1 $(IMAGE) run-tests

integration:
	$(REQUIRE_IMAGE)
	$(DOCKER_RUN) -e SKIP_LINT=1 -e SKIP_CHECKOV=1 -e SKIP_UNIT=1 -e SKIP_POLICY=1 -e SKIP_MOTO_COVERAGE=1 -e SKIP_SNAPSHOT=1 $(IMAGE) run-tests

snapshot:
	$(REQUIRE_IMAGE)
	$(DOCKER_RUN) -e SKIP_LINT=1 -e SKIP_CHECKOV=1 -e SKIP_UNIT=1 -e SKIP_POLICY=1 -e SKIP_MOTO_COVERAGE=1 -e SKIP_INTEGRATION=1 $(IMAGE) run-tests

update-snapshot:
	$(REQUIRE_IMAGE)
	$(DOCKER_RUN) -e SKIP_LINT=1 -e SKIP_CHECKOV=1 -e SKIP_UNIT=1 -e SKIP_POLICY=1 -e SKIP_MOTO_COVERAGE=1 -e SKIP_INTEGRATION=1 -e UPDATE_SNAPSHOT=1 $(IMAGE) run-tests

new-module:
ifndef NAME
	@echo "usage: make new-module NAME=<module-name>"; exit 2
endif
	./scripts/new-module.sh $(NAME)

clean:
	rm -rf .terraform/ tfplan.json *.tfstate *.tfstate.* checkov.sarif
	@echo "cleaned local state; snapshots/ kept (committed)"
