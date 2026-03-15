# iknow-schemas

Canonical home for Avro schemas shared across the iknow platform. This repository is the source of truth for all schema definitions and the script that publishes them to the Karapace schema registry.

---

## Schema Naming Conventions

Subjects follow a structured naming pattern to make the origin and role of each schema unambiguous.

| Topic | Subject | Schema File | Compatibility |
|---|---|---|---|
| `zendesk.raw-event` | `zendesk.raw-event-value` | `schemas/zendesk.raw-event-value.avsc` | `NONE` |
| `zendesk.ticket` | `zendesk.ticket.raw-value` | `schemas/zendesk.ticket.raw-value.avsc` | `BACKWARD_TRANSITIVE` |
| `iknow.ticket.canonical` | `iknow.ticket.canonical-value` | `schemas/iknow.ticket.canonical-value.avsc` | `FULL_TRANSITIVE` |
| `iknow.ticket.embedding` | `iknow.ticket.embedding-value` | `schemas/iknow.ticket.embedding-value.avsc` | `BACKWARD_TRANSITIVE` |

### Naming Rules

- **Source-specific schemas**: `{source}.{entity}.{key|value}`
  - Example: `zendesk.ticket.raw-value`
- **Cross-source canonical schemas**: `iknow.{entity}-value` or `iknow.{entity}.{variant}-value`
  - Example: `iknow.ticket.canonical-value`

### Partition Key Convention

Kafka partition keys use the format `{org_id}:{external_id}` to ensure all events for a given tenant+entity land on the same partition.

### Compatibility Defaults and Overrides

- **Default compatibility**: `BACKWARD_TRANSITIVE` for all subjects
- **Per-subject overrides**: declared in `schemas/_manifest.yaml`

---

## How to Add a New Schema

1. Create `schemas/{subject}.avsc` — name the file exactly as you want the Karapace subject to be named (minus the `.avsc` extension).
2. Write a valid Avro schema JSON in that file. Use namespace `ai.iknow.{source}` for source-specific schemas or `ai.iknow` for canonical schemas.
3. If this schema requires a non-default compatibility level, add an entry to `schemas/_manifest.yaml`:
   ```yaml
   overrides:
     your.subject-value:
       compatibility: FULL_TRANSITIVE
   ```
4. Validate locally:
   ```bash
   make validate
   ```
5. Open a PR. The CI workflow runs `make validate` on every PR touching `schemas/**`.
6. Merge to `main`. CI automatically publishes via `make publish-schemas`.

---

## How Schemas Get Published

Schemas are published to the Karapace schema registry by `scripts/publish-schemas.sh`. The script:

1. Iterates over every `schemas/*.avsc` file (sorted, skipping `_manifest.yaml`).
2. Derives the subject name from the filename (strips `.avsc`).
3. Reads the compatibility override from `_manifest.yaml`, falling back to `BACKWARD_TRANSITIVE`.
4. Issues a `PUT /config/{subject}` to set compatibility.
5. Issues a `POST /subjects/{subject}/versions` to register the schema.
6. Prints the schema ID returned by Karapace.

### CI (automatic)

The `.github/workflows/ci.yml` workflow triggers on any push to `main` that touches `schemas/**` and runs `make publish-schemas` using the `KARAPACE_URL` secret configured at the org level.

### Local publish

```bash
make publish-schemas KARAPACE_URL=http://192.168.88.10:30081
```

You can also inspect registered subjects:

```bash
make list-subjects KARAPACE_URL=http://192.168.88.10:30081
```
