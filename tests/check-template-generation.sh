#!/usr/bin/env bash
# tests/test_template_generation.sh — Assert templates/agent.yaml is the
# current output of scripts/build-template.sh (skel + provision/*.sh).
# HOST-side (no Lima): deliberately NOT named test_*.sh so run-tests.sh does
# not pipe it into a guest. Runs in CI and locally.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "${HERE}/.." && pwd)"
if "${REPO_ROOT}/scripts/build-template.sh" --check; then
  echo "PASS: templates/agent.yaml is up to date with the skeleton and provision scripts"
else
  echo "FAIL: templates/agent.yaml is stale — run scripts/build-template.sh and commit the result" >&2
  exit 1
fi

# The Lima template installs the forgejo-cli client (fj) and carries no network
# entry for the shared forge network: `vrg-vm` adds that for a forge identity only
# (vergil-project/vergil-tooling#5694), so the template stays network-neutral.
TEMPLATE="${REPO_ROOT}/templates/agent.yaml"
grep -Eq '^[[:space:]]*# vergil-fj-install$' "${TEMPLATE}" \
  || { echo "FAIL: templates/agent.yaml has no fj install (the '# vergil-fj-install' entry)" >&2; exit 1; }
grep -q 'forgejo-cli-aarch64-linux\.tar\.gz' "${TEMPLATE}" \
  || { echo "FAIL: templates/agent.yaml does not install the forgejo-cli arm64 release" >&2; exit 1; }
if grep -Eq '^[[:space:]]*(networks:|- lima:|vzNAT|socketVMNet)' "${TEMPLATE}"; then
  echo "FAIL: templates/agent.yaml names a network; the shared network is added by vrg-vm for a forge identity only" >&2
  exit 1
fi
echo "PASS: templates/agent.yaml installs fj and has no networks: entry"

# Every failure below is reported before the script exits, so one run names them all.
SKEL="${REPO_ROOT}/templates/agent.yaml.skel"
failed=0

# (a) bootcmd (`- mode: boot`) runs in cloud-init's network stage, before D-Bus is up,
# so a boot entry must not call a D-Bus client. systemctl is allowed only with the
# read-only is-active/is-enabled/is-failed actions. An entry runs from its `- mode: boot`
# line to the next non-indented, non-comment line; comment and blank lines are skipped.
dbus_violations() {  # dbus_violations <file>: one FAIL line per violation
  awk -v file="$1" '
    /^- mode: boot/ { inblk = 1; next }
    inblk && /^[^[:space:]#]/ { inblk = 0 }
    inblk && /^[[:space:]]*(#|$)/ { next }
    inblk {
      n = split("networkctl busctl resolvectl hostnamectl timedatectl loginctl", cl, " ")
      for (i = 1; i <= n; i++)
        if ($0 ~ ("(^|[^[:alnum:]_./-])" cl[i] "([^[:alnum:]_-]|$)"))
          printf "FAIL: %s:%d: mode: boot calls D-Bus client %s (bootcmd runs before D-Bus is up): %s\n", file, NR, cl[i], $0
      t = $0
      gsub(/systemctl[[:space:]]+(is-active|is-enabled|is-failed)/, "", t)
      if (t ~ /systemctl/)
        printf "FAIL: %s:%d: mode: boot calls systemctl with a non-read-only action (a D-Bus client): %s\n", file, NR, $0
    }
  ' "$1"
}
for f in "${SKEL}" "${TEMPLATE}"; do
  out="$(dbus_violations "$f")"
  if [ -n "$out" ]; then printf '%s\n' "$out" >&2; failed=1; fi
done

# (b) fj (forgejo-cli 0.7.0) has no --version; its version command is `fj version`.
# No skeleton, template or provision script may invoke fj with --version, and the fj
# install check must run `"$FJ_BIN" version`.
fj_version_re='FJ_BIN\}?"?[[:space:]]+--version|(^|[^[:alnum:]_./-])fj[[:space:]]+--version'
if grep -En "${fj_version_re}" "${SKEL}" "${TEMPLATE}" "${REPO_ROOT}"/templates/provision/*.sh; then
  echo "FAIL: fj is invoked with --version (forgejo-cli 0.7.0 has no --version; use 'fj version')" >&2
  failed=1
fi
for f in "${SKEL}" "${TEMPLATE}"; do
  if ! grep -qF "\"\$FJ_BIN\" version >/dev/null" "${f}"; then
    echo "FAIL: ${f} does not check fj with '\"\$FJ_BIN\" version >/dev/null'" >&2
    failed=1
  fi
done

[ "${failed}" = 0 ] || exit 1
echo "PASS: no bootcmd (mode: boot) entry calls a D-Bus client; fj is checked with 'fj version'"
