#!/usr/bin/env bash
# publish-schemas.sh
# Publishes all Avro schemas in schemas/*.avsc to a Karapace schema registry.
#
# Usage:
#   KARAPACE_URL=http://192.168.88.10:30081 bash scripts/publish-schemas.sh
#   # or via Make:
#   make publish-schemas KARAPACE_URL=http://192.168.88.10:30081

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SCHEMAS_DIR="${REPO_ROOT}/schemas"
MANIFEST="${SCHEMAS_DIR}/_manifest.yaml"
DEFAULT_COMPATIBILITY="BACKWARD_TRANSITIVE"

# ── Validate required env ────────────────────────────────────────────────────

if [[ -z "${KARAPACE_URL:-}" ]]; then
  echo "ERROR: KARAPACE_URL is not set." >&2
  echo "  Usage: KARAPACE_URL=http://host:port bash scripts/publish-schemas.sh" >&2
  exit 1
fi

KARAPACE_URL="${KARAPACE_URL%/}"  # strip trailing slash

# ── Helpers ──────────────────────────────────────────────────────────────────

# Read the compatibility override for a given subject from _manifest.yaml.
# Falls back to DEFAULT_COMPATIBILITY if the subject is not listed.
get_compatibility() {
  local subject="$1"
  python3 - "${MANIFEST}" "${subject}" "${DEFAULT_COMPATIBILITY}" <<'EOF'
import sys, re

manifest_path, subject, default = sys.argv[1], sys.argv[2], sys.argv[3]

try:
    with open(manifest_path) as f:
        content = f.read()
except FileNotFoundError:
    print(default)
    sys.exit(0)

# Simple YAML parsing: look for the subject key followed by a compatibility line.
# Avoids a hard PyYAML dependency while remaining readable.
# Expected structure:
#   overrides:
#     some.subject-value:
#       compatibility: FULL_TRANSITIVE
pattern = re.compile(
    r'^\s{2,}' + re.escape(subject) + r':\s*\n'
    r'(?:.*\n)*?'
    r'\s+compatibility:\s*(\S+)',
    re.MULTILINE,
)
match = pattern.search(content)
if match:
    print(match.group(1))
else:
    print(default)
EOF
}

# ── Main publish loop ────────────────────────────────────────────────────────

published=0
failed=0
skipped=0

echo ""
echo "Publishing schemas to ${KARAPACE_URL}"
echo "────────────────────────────────────────────────────────────"

for schema_file in $(ls -1 "${SCHEMAS_DIR}"/*.avsc 2>/dev/null | sort); do
  filename="$(basename "${schema_file}")"
  subject="${filename%.avsc}"

  echo ""
  echo "Subject: ${subject}"
  echo "  File:  ${schema_file}"

  # Derive compatibility
  compat="$(get_compatibility "${subject}")"
  echo "  Compatibility: ${compat}"

  # ── Step 1: Set compatibility ──────────────────────────────────────────────
  http_status=$(curl -sf -o /dev/null -w "%{http_code}" \
    -X PUT \
    -H "Content-Type: application/vnd.schemaregistry.v1+json" \
    -d "{\"compatibility\": \"${compat}\"}" \
    "${KARAPACE_URL}/config/${subject}" 2>&1) || {
    echo "  ERROR: Failed to set compatibility for '${subject}' (HTTP ${http_status:-unknown})" >&2
    failed=$((failed + 1))
    continue
  }
  echo "  Compatibility set (HTTP ${http_status})"

  # ── Step 2: Register schema ────────────────────────────────────────────────
  # Escape the .avsc file content as a JSON string value
  schema_json=$(python3 -c "
import json, sys
with open(sys.argv[1]) as f:
    content = f.read()
# Validate it's valid JSON first
try:
    json.loads(content)
except json.JSONDecodeError as e:
    print(f'ERROR: Invalid JSON in schema file: {e}', file=sys.stderr)
    sys.exit(1)
# Produce the Karapace registration payload
print(json.dumps({'schema': content}))
" "${schema_file}") || {
    echo "  ERROR: Failed to prepare schema payload for '${subject}'" >&2
    failed=$((failed + 1))
    continue
  }

  response=$(curl -sf \
    -X POST \
    -H "Content-Type: application/vnd.schemaregistry.v1+json" \
    -d "${schema_json}" \
    "${KARAPACE_URL}/subjects/${subject}/versions") || {
    echo "  ERROR: Failed to register schema '${subject}'" >&2
    echo "  Hint: Check that Karapace is reachable at ${KARAPACE_URL}" >&2
    failed=$((failed + 1))
    continue
  }

  schema_id=$(echo "${response}" | python3 -c "import json,sys; print(json.load(sys.stdin).get('id','?'))")
  echo "  Registered — schema ID: ${schema_id}"
  published=$((published + 1))
done

# ── Summary ──────────────────────────────────────────────────────────────────

echo ""
echo "════════════════════════════════════════════════════════════"
echo "  Published : ${published}"
echo "  Failed    : ${failed}"
echo "  Skipped   : ${skipped}"
echo "════════════════════════════════════════════════════════════"
echo ""

if [[ ${failed} -gt 0 ]]; then
  echo "ERROR: ${failed} schema(s) failed to publish." >&2
  exit 1
fi
