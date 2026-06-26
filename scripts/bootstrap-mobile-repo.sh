#!/usr/bin/env bash
# Bootstrap the shoestore-mobile Flutter repository (run locally with your GitHub credentials).
set -euo pipefail

REPO="${1:-SeyiAyo/shoestore-mobile}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCAFFOLD_DIR="$(cd "${SCRIPT_DIR}/../mobile-scaffold" && pwd)"
WORKDIR="${TMPDIR:-/tmp}/shoestore-mobile-bootstrap"

echo "==> Creating Flutter project in ${WORKDIR}"
rm -rf "${WORKDIR}"
flutter create --org com.shoestore --project-name shoestore_mobile "${WORKDIR}"

echo "==> Overlaying Shoe Store scaffold"
cp "${SCAFFOLD_DIR}/pubspec.yaml" "${WORKDIR}/"
cp "${SCAFFOLD_DIR}/analysis_options.yaml" "${WORKDIR}/"
cp "${SCAFFOLD_DIR}/README.md" "${WORKDIR}/"
cp -R "${SCAFFOLD_DIR}/lib/." "${WORKDIR}/lib/"
cp -R "${SCAFFOLD_DIR}/test/." "${WORKDIR}/test/"
cp -R "${SCAFFOLD_DIR}/.github/." "${WORKDIR}/.github/"
mkdir -p "${WORKDIR}/docs"
cp "${SCAFFOLD_DIR}/docs/devops.md" "${WORKDIR}/docs/"

cd "${WORKDIR}"
flutter pub get
flutter analyze
flutter test

echo "==> Creating GitHub repository ${REPO}"
gh repo create "${REPO}" --public --source=. --remote=origin --push \
  --description "Flutter mobile app for the Shoe Store API"

echo "==> Done. Repository: https://github.com/${REPO}"
