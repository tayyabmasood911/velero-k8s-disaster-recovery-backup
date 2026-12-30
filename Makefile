.PHONY: help lint test validate clean

help:
	@echo "Available commands:"
	@echo "  make lint      - Lint YAML manifests, iam-policy.json, and shell scripts"
	@echo "  make test      - Run pytest validation suite"
	@echo "  make validate  - Run lint and test checks"
	@echo "  make clean     - Remove Python cache artifacts"

lint:
	yamllint -d "{extends: relaxed, rules: {line-length: disable}}" *.yaml examples/ .github/workflows/ci.yml
	python3 -m json.tool iam-policy.json > /dev/null
	bash -n scripts/verify-restore.sh

test:
	pytest tests/test_validation.py -v

validate: lint test

clean:
	find . -type f -name "*.pyc" -delete
	find . -type d -name "__pycache__" -exec rm -rf {} +
