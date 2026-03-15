#!/usr/bin/env python3
"""
validate-schemas.py
Validates that every .avsc file in schemas/ is well-formed JSON.

NOTE: This only checks JSON validity. For full Avro semantic validation
(field types, record references, namespace resolution) install avro-tools
and run:
  java -jar avro-tools.jar compile schema schemas/*.avsc /tmp/avro-out
"""

import json
import os
import sys

schemas_dir = os.path.join(os.path.dirname(__file__), "..", "schemas")
schema_files = sorted(
    f for f in os.listdir(schemas_dir) if f.endswith(".avsc")
)

if not schema_files:
    print("No .avsc files found in schemas/")
    sys.exit(0)

errors = []
for fname in schema_files:
    path = os.path.join(schemas_dir, fname)
    try:
        json.load(open(path))
        print(f"  OK    {os.path.relpath(path)}")
    except json.JSONDecodeError as e:
        print(f"  FAIL  {os.path.relpath(path)}: {e}")
        errors.append(path)

print()
if errors:
    print(f"Validation failed: {len(errors)} file(s) have JSON errors.")
    sys.exit(1)
else:
    print(f"All {len(schema_files)} schema(s) are valid JSON.")
