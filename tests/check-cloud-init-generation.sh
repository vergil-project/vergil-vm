#!/usr/bin/env bash
# tests/check-cloud-init-generation.sh — Assert all committed cloud-init.yaml files are
# the current output of scripts/build-cloud-init.sh (skeleton + templates/provision/*.sh).
# HOST-side, no tofu. check-* prefix keeps it out of the run-tests.sh in-guest glob.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "${HERE}/.." && pwd)"
if "${ROOT}/scripts/build-cloud-init.sh" --check; then
  echo "PASS: all provider vm cloud-init.yaml files are up to date with provision scripts"
else
  echo "FAIL: cloud-init.yaml stale — run scripts/build-cloud-init.sh and commit" >&2
  exit 1
fi

# The cloud backends are unchanged by the Lima-only fj client: no provider's cloud-init
# installs fj (forgejo-cli) or touches a network.
for f in "${ROOT}"/opentofu/modules/*/vm/cloud-init.yaml "${ROOT}"/opentofu/modules/*/vm/cloud-init.yaml.skel; do
  if grep -Eiq 'forgejo-cli|vergil-fj-install|forge\.home\.arpa|(^|[^[:alnum:]_-])fj([^[:alnum:]_-]|$)' "$f"; then
    echo "FAIL: ${f#"${ROOT}"/} installs or mentions fj; the client is Lima-only" >&2
    exit 1
  fi
  if grep -Eq '^[[:space:]]*(networks:|- lima:|vzNAT|socketVMNet)' "$f"; then
    echo "FAIL: ${f#"${ROOT}"/} carries a network entry for the forge network" >&2
    exit 1
  fi
done
echo "PASS: no provider cloud-init installs fj or changes a network"
