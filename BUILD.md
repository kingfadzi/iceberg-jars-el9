# BUILD

Lab-side cutting of an `iceberg-jars-el9` release.

## Pre-reqs

- Network egress to `repo1.maven.org` (lab side).
- `gh` CLI on PATH (>= 2.0).
- GitHub PAT with `repo` scope in `GITHUB_API_TOKEN` (or `GH_TOKEN` /
  `GITHUB_TOKEN`).
- `curl`, `sha256sum`, `bash` (any modern coreutils).

No Docker, no Maven, no Java required — the script only downloads
pre-built JARs and computes hashes.

## Cut a release

```bash
export GITHUB_API_TOKEN=ghp_...   # PAT with `repo` scope
ICEBERG_VERSION=1.7.0 \
OPENLINEAGE_VERSION=1.27.0 \
  ./build/build-release.sh
```

Tag is auto-computed as `v${ICEBERG_VERSION}-ol${OPENLINEAGE_VERSION}-el9`.

## Env vars

| Var | Default | What |
|---|---|---|
| `ICEBERG_VERSION` | (required) | e.g. `1.7.0` |
| `OPENLINEAGE_VERSION` | (required) | e.g. `1.27.0` |
| `SCALA_VERSION` | `2.12` | Spark 3.5 builds against 2.12; bump if upgrading Spark |
| `SPARK_MAJOR` | `3.5` | major.minor for the iceberg-spark-runtime coord |
| `GH_REPO` | `kingfadzi/iceberg-jars-el9` | override for forks/mirrors |
| `MAVEN_BASE_URL` | `https://repo1.maven.org/maven2` | override for an internal proxy |
| `SKIP_RELEASE` | `0` | set `1` to download + checksum only |

## What ends up where

| Path | What |
|---|---|
| `dist/iceberg-spark-runtime-3.5_2.12-<ver>.jar` | curled from `${MAVEN_BASE_URL}/org/apache/iceberg/iceberg-spark-runtime-3.5_2.12/<ver>/...` |
| `dist/iceberg-aws-bundle-<ver>.jar` | curled from `${MAVEN_BASE_URL}/org/apache/iceberg/iceberg-aws-bundle/<ver>/...` |
| `dist/openlineage-spark_2.12-<ol-ver>.jar` | curled from `${MAVEN_BASE_URL}/io/openlineage/openlineage-spark_2.12/<ol-ver>/...` |
| `dist/SHA256SUMS` | `sha256sum` over the three JARs above |

On `SKIP_RELEASE=0` (default), all four files become assets of the
new GitHub release.

## Re-cutting an existing tag

`gh release create` fails fast if the tag exists. To re-cut:

```bash
gh release delete v1.7.0-ol1.27.0-el9 \
  --repo kingfadzi/iceberg-jars-el9 \
  --yes --cleanup-tag
./build/build-release.sh
```

## Troubleshooting

**`curl ... 404`**: the version doesn't exist on Maven Central. Check
`https://search.maven.org` for the artefact name; iceberg-spark-runtime
uses the `iceberg-spark-runtime-${SPARK_MAJOR}_${SCALA_VERSION}` coord.

**`gh release create` fails on auth**: confirm `gh auth status` shows
your token. The PAT needs `repo` scope (not just `public_repo`).

**Release assets missing one of the three JARs**: gh release upload
is atomic per-file but not transactional across the set. Re-run the
script with `SKIP_RELEASE=0` — it'll fail because the tag exists, but
you can `gh release upload <tag> <file>` to add the missing one
without re-cutting.
