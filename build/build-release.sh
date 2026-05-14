#!/usr/bin/env bash
#
# Lab-side build & release script for iceberg-jars-el9.
#
# Unlike the other kingfadzi/*-el9 repos, this one ships pure binary
# artefacts -- there is no Dockerfile, no tarball repack. The lab's job
# is straightforward:
#
#   1. download three JARs from Maven Central:
#        - iceberg-spark-runtime-3.5_2.12-${ICEBERG_VERSION}.jar
#        - iceberg-aws-bundle-${ICEBERG_VERSION}.jar
#        - openlineage-spark_2.12-${OPENLINEAGE_VERSION}.jar
#   2. compute SHA256SUMS over the three files
#   3. publish a GitHub release at tag
#        v${ICEBERG_VERSION}-ol${OPENLINEAGE_VERSION}-el9
#      and attach all three JARs + SHA256SUMS as assets
#
# Why a dedicated repo: on-prem deploys can't egress to repo1.maven.org.
# Mirroring three Maven coordinates one-by-one into the internal Maven proxy
# is doable but couples our deploy to ops' Artifactory readiness. Shipping
# them as GitHub release assets means the same `*_RELEASE_BASE_URL` mirror
# the rest of the stack already uses serves these too -- no new ops surface.
#
# Required:
#   ICEBERG_VERSION       Iceberg release (e.g. 1.7.0). Required.
#   OPENLINEAGE_VERSION   OpenLineage-Spark release (e.g. 1.27.0). Required.
#   gh CLI on PATH; GitHub PAT in GITHUB_API_TOKEN (or GH_TOKEN /
#                         GITHUB_TOKEN) with `repo` scope.
#
# Optional env (defaults shown):
#   GH_REPO=kingfadzi/iceberg-jars-el9
#   MAVEN_BASE_URL=https://repo1.maven.org/maven2
#   SCALA_VERSION=2.12     Scala binary version Spark 3.5 builds against.
#   SPARK_MAJOR=3.5        Spark major.minor for iceberg-spark-runtime.
#   SKIP_RELEASE=0         set to 1 to download + checksum only, no upload.
#
# Re-running with the same versions is idempotent: gh release create
# fails fast if the tag already exists; use `gh release delete ...`
# first if you need to re-cut.

set -euo pipefail

# --- env / defaults ---------------------------------------------------------

: "${ICEBERG_VERSION:?ICEBERG_VERSION is required (e.g. 1.7.0)}"
: "${OPENLINEAGE_VERSION:?OPENLINEAGE_VERSION is required (e.g. 1.27.0)}"
: "${GH_REPO:=kingfadzi/iceberg-jars-el9}"
: "${MAVEN_BASE_URL:=https://repo1.maven.org/maven2}"
: "${SCALA_VERSION:=2.12}"
: "${SPARK_MAJOR:=3.5}"
: "${SKIP_RELEASE:=0}"

# Token shape compatibility -- gh prefers GH_TOKEN.
if [[ -z "${GH_TOKEN:-}" && -n "${GITHUB_API_TOKEN:-}" ]]; then
  export GH_TOKEN="${GITHUB_API_TOKEN}"
fi
if [[ -z "${GH_TOKEN:-}" && -n "${GITHUB_TOKEN:-}" ]]; then
  export GH_TOKEN="${GITHUB_TOKEN}"
fi

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="${REPO_ROOT}/dist"
TAG="v${ICEBERG_VERSION}-ol${OPENLINEAGE_VERSION}-el9"

ICEBERG_SPARK_RUNTIME="iceberg-spark-runtime-${SPARK_MAJOR}_${SCALA_VERSION}-${ICEBERG_VERSION}.jar"
ICEBERG_AWS_BUNDLE="iceberg-aws-bundle-${ICEBERG_VERSION}.jar"
OL_SPARK="openlineage-spark_${SCALA_VERSION}-${OPENLINEAGE_VERSION}.jar"

# Maven group/artifact paths. iceberg-spark-runtime uses the iceberg-spark-runtime-3.5_2.12
# coordinate; iceberg-aws-bundle is its own coord; openlineage-spark lives under
# io.openlineage:openlineage-spark_2.12.
ICEBERG_SPARK_RUNTIME_URL="${MAVEN_BASE_URL}/org/apache/iceberg/iceberg-spark-runtime-${SPARK_MAJOR}_${SCALA_VERSION}/${ICEBERG_VERSION}/${ICEBERG_SPARK_RUNTIME}"
ICEBERG_AWS_BUNDLE_URL="${MAVEN_BASE_URL}/org/apache/iceberg/iceberg-aws-bundle/${ICEBERG_VERSION}/${ICEBERG_AWS_BUNDLE}"
OL_SPARK_URL="${MAVEN_BASE_URL}/io/openlineage/openlineage-spark_${SCALA_VERSION}/${OPENLINEAGE_VERSION}/${OL_SPARK}"

echo "iceberg-jars-el9 build:"
echo "  ICEBERG_VERSION     = ${ICEBERG_VERSION}"
echo "  OPENLINEAGE_VERSION = ${OPENLINEAGE_VERSION}"
echo "  SCALA_VERSION       = ${SCALA_VERSION}"
echo "  SPARK_MAJOR         = ${SPARK_MAJOR}"
echo "  TAG                 = ${TAG}"
echo "  GH_REPO             = ${GH_REPO}"
echo

# --- fetch ------------------------------------------------------------------

mkdir -p "${DIST}"
rm -f "${DIST}/SHA256SUMS"

for url in "${ICEBERG_SPARK_RUNTIME_URL}" "${ICEBERG_AWS_BUNDLE_URL}" "${OL_SPARK_URL}"; do
  fname="$(basename "${url}")"
  out="${DIST}/${fname}"
  echo "→ fetching ${url}"
  curl --fail --silent --show-error --location \
       --connect-timeout 30 --max-time 600 \
       --output "${out}" \
       "${url}"
done

# --- checksum ---------------------------------------------------------------

( cd "${DIST}" && sha256sum \
    "${ICEBERG_SPARK_RUNTIME}" \
    "${ICEBERG_AWS_BUNDLE}" \
    "${OL_SPARK}" \
    > SHA256SUMS )

echo
echo "Built ${DIST}/:"
( cd "${DIST}" && ls -lh *.jar SHA256SUMS )
echo
echo "SHA256SUMS:"
cat "${DIST}/SHA256SUMS" | sed 's/^/  /'
echo

# --- release ---------------------------------------------------------------

if [[ "${SKIP_RELEASE}" == "1" ]]; then
  echo "SKIP_RELEASE=1 -- skipping GitHub release upload."
  exit 0
fi

# gh release create is non-idempotent on existing tags; check first.
if gh release view "${TAG}" --repo "${GH_REPO}" >/dev/null 2>&1; then
  echo "Release ${TAG} already exists on ${GH_REPO}."
  echo "To re-cut, run: gh release delete ${TAG} --repo ${GH_REPO} --yes --cleanup-tag"
  exit 1
fi

echo "→ creating release ${TAG} on ${GH_REPO}"
gh release create "${TAG}" \
  --repo "${GH_REPO}" \
  --title "iceberg ${ICEBERG_VERSION} + openlineage-spark ${OPENLINEAGE_VERSION} (Scala ${SCALA_VERSION}, Spark ${SPARK_MAJOR}, EL9)" \
  --notes "Iceberg ${ICEBERG_VERSION} + OpenLineage-Spark ${OPENLINEAGE_VERSION} JARs for the datapoc lakehouse stack.

Assets:
- \`${ICEBERG_SPARK_RUNTIME}\`
- \`${ICEBERG_AWS_BUNDLE}\`
- \`${OL_SPARK}\`
- \`SHA256SUMS\`

Source coordinates (Maven Central):
- \`org.apache.iceberg:iceberg-spark-runtime-${SPARK_MAJOR}_${SCALA_VERSION}:${ICEBERG_VERSION}\`
- \`org.apache.iceberg:iceberg-aws-bundle:${ICEBERG_VERSION}\`
- \`io.openlineage:openlineage-spark_${SCALA_VERSION}:${OPENLINEAGE_VERSION}\`

Consumed by \`docker/{spark,airflow}/Dockerfile\` in
\`kingfadzi/data-platform-bootstrap\` via the
\`ICEBERG_JARS_RELEASE_BASE_URL\` env var, so on-prem deploys curl
from a single mirrored URL instead of touching maven.org." \
  --target main \
  "${DIST}/${ICEBERG_SPARK_RUNTIME}" \
  "${DIST}/${ICEBERG_AWS_BUNDLE}" \
  "${DIST}/${OL_SPARK}" \
  "${DIST}/SHA256SUMS"

echo
echo "✓ Release ${TAG} published at https://github.com/${GH_REPO}/releases/tag/${TAG}"
