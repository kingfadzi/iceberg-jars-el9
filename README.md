# iceberg-jars-el9

Apache Iceberg + OpenLineage-Spark JAR vendoring for the datapoc
lakehouse stack — Maven Central artefacts repackaged as GitHub
release assets so on-prem deploys (which can't egress to
`repo1.maven.org`) curl them from a single mirrored URL.

Unique among the `kingfadzi/*-el9` family in that it ships pure
binary artefacts — no Dockerfile, no tarball repack. Releases
exist to bundle three JARs with sha256sums under a single tag.

## What's in each release

| Asset | Source coord | Used by |
|---|---|---|
| `iceberg-spark-runtime-3.5_2.12-<ver>.jar` | `org.apache.iceberg:iceberg-spark-runtime-3.5_2.12:<ver>` | Spark driver/worker (read/write Iceberg tables) |
| `iceberg-aws-bundle-<ver>.jar` | `org.apache.iceberg:iceberg-aws-bundle:<ver>` | Spark, for the S3 file IO when talking to SeaweedFS / S3 / GCS / ADLS |
| `openlineage-spark_2.12-<ol-ver>.jar` | `io.openlineage:openlineage-spark_2.12:<ol-ver>` | Spark listener that emits OpenLineage events to Marquez |
| `SHA256SUMS` | computed at release time | Used by the consuming Dockerfiles to verify download integrity |

## Tag scheme

`v<iceberg-version>-ol<openlineage-version>-el9`

e.g. `v1.7.0-ol1.27.0-el9`. Encodes both versions because OpenLineage
bumps independently of Iceberg; without this you'd either need to
fake-bump one or accept stale pins.

## Cutting a release

```bash
export GITHUB_API_TOKEN=ghp_...
ICEBERG_VERSION=1.7.0 \
OPENLINEAGE_VERSION=1.27.0 \
  ./build/build-release.sh
```

See `BUILD.md` for env vars, pre-reqs, and troubleshooting.

## Consuming the release

In the datapoc deploy (`kingfadzi/data-platform-bootstrap`), set:

```
ICEBERG_JARS_RELEASE_BASE_URL=https://github.com/kingfadzi/iceberg-jars-el9/releases/download
ICEBERG_JARS_RELEASE_TAG=v1.7.0-ol1.27.0-el9
```

On-prem operators replace `ICEBERG_JARS_RELEASE_BASE_URL` with the
internal mirror that re-hosts the GH release assets. Same pattern
as `TRINO_RELEASE_BASE_URL`, `LIGHTDASH_RELEASE_BASE_URL`, etc.

## Related repos

- `kingfadzi/trino-el9` — Trino server
- `kingfadzi/lakekeeper-el9` — Iceberg REST catalog
- `kingfadzi/seaweedfs-el9` — Apache-2.0 S3 backend
- `kingfadzi/marquez-el9` — OpenLineage backend (consumes events
  emitted by the openlineage-spark JAR shipped here)
- `kingfadzi/cube-el9` — semantic layer
- `kingfadzi/lightdash-el9` — BI
