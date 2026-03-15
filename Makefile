.DEFAULT_GOAL := help

# ──────────────────────────────────────────────
# Help
# ──────────────────────────────────────────────

.PHONY: help
help: ## Show this help message
	@awk 'BEGIN {FS = ":.*##"; printf "\nUsage:\n  make \033[36m<target>\033[0m\n\nTargets:\n"} \
	/^[a-zA-Z_-]+:.*?##/ { printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

# ──────────────────────────────────────────────
# Validation
# ──────────────────────────────────────────────

.PHONY: validate
validate: ## Validate all .avsc files are well-formed JSON (full Avro semantic validation requires avro-tools)
	@echo "Validating .avsc files as JSON..."
	@# NOTE: scripts/validate-schemas.py only checks JSON validity.
	@# For full Avro semantic validation (field types, record references, namespace
	@# resolution) install avro-tools and run:
	@#   java -jar avro-tools.jar compile schema schemas/*.avsc /tmp/avro-out
	@python3 scripts/validate-schemas.py

# ──────────────────────────────────────────────
# Publishing
# ──────────────────────────────────────────────

.PHONY: publish-schemas
publish-schemas: ## Publish all schemas to Karapace. Requires KARAPACE_URL env var.
ifndef KARAPACE_URL
	$(error KARAPACE_URL is not set. Usage: make publish-schemas KARAPACE_URL=http://host:port)
endif
	@bash scripts/publish-schemas.sh

.PHONY: list-subjects
list-subjects: ## List all registered subjects in Karapace. Requires KARAPACE_URL env var.
ifndef KARAPACE_URL
	$(error KARAPACE_URL is not set. Usage: make list-subjects KARAPACE_URL=http://host:port)
endif
	@curl -sf "$(KARAPACE_URL)/subjects" | python3 -m json.tool

# ──────────────────────────────────────────────
# Code Generation (future)
# ──────────────────────────────────────────────

.PHONY: codegen-go
codegen-go: ## TODO: Generate Go structs from Avro schemas using gogen-avro
	@# TODO: Implement Go code generation.
	@# Suggested tool: https://github.com/actgardner/gogen-avro
	@# Example: gogen-avro --package avro gen/ schemas/*.avsc
	@echo "codegen-go is not yet implemented. See Makefile for details."

.PHONY: codegen-python
codegen-python: ## TODO: Generate Python dataclasses from Avro schemas
	@# TODO: Implement Python code generation.
	@# Suggested tool: https://github.com/aaltodsg/instans or avro-python3 + dataclasses
	@# Alternatively, use fastavro with schema-based record generation.
	@echo "codegen-python is not yet implemented. See Makefile for details."
