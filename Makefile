IMAGE ?= postgres-spatial:test
PYTHON ?= python3

.PHONY: build test check
build:
	docker buildx build --platform linux/amd64 --load --tag $(IMAGE) .

test:
	$(PYTHON) tests/smoke.py --image $(IMAGE)

check: build
	$(PYTHON) tests/smoke.py --image $(IMAGE)
