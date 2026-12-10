#!/bin/bash
# tests/test_host_access.sh — Assert the VM's access to the host gateway is limited
# (templates/lima/host-access.sh). Auto-discovered by run-tests.sh; runs in-guest
# against a built Lima VM. The host-side counterpart is tests/check-host-access.sh.
set -euo pipefail

fail() { echo "test_host_access: FAIL — $1" >&2; exit 1; }

UNIT=vergil-host-access.service
systemctl is-enabled --quiet "$UNIT" || fail "$UNIT is not enabled for boot"
systemctl is-active --quiet "$UNIT" || fail "$UNIT is not active"

rules="$(sudo nft list chain inet vergil_host_access output)" || fail "the vergil_host_access table is not loaded"
grep -q 'meta l4proto { tcp, udp } drop' <<<"$rules" || fail "the drop rule is not loaded"

# The guest's SSH replies to the gateway pass by port, in the output chain only.
grep -Eq 'tcp sport 22 tcp flags & \(?syn\)? == 0 accept' <<<"$rules" \
  || fail "the SSH reply rule is not loaded in the output chain"
forward="$(sudo nft list chain inet vergil_host_access forward)" || fail "the forward chain is not loaded"
if grep -Eq 'tcp sport 22 tcp flags & \(?syn\)? == 0 accept' <<<"$forward"; then
  fail "the SSH reply rule is loaded in the forward chain"
fi

gateway="$(ip -j -4 route show default | jq -er '.[0].gateway')" || fail "no default route"

# DNS still resolves through the gateway.
resolvectl query --legacy example.com >/dev/null 2>&1 || fail "DNS does not resolve"

# A new connection to another gateway port is dropped: it times out, it is not refused.
rc=0
timeout 3 bash -c "exec 3<>/dev/tcp/${gateway}/22" 2>/dev/null || rc=$?
[ "$rc" = 124 ] || fail "a connection to ${gateway}:22 was not dropped (exit ${rc})"

# The forge's port is not allowed on the gateway: no rule names it, and a connection to it
# there is dropped.
grep -q '3300' <<<"$rules" && fail "the loaded output chain names port 3300"
rc=0
timeout 3 bash -c "exec 3<>/dev/tcp/${gateway}/3300" 2>/dev/null || rc=$?
[ "$rc" = 124 ] || fail "a connection to ${gateway}:3300 was not dropped (exit ${rc})"

# The VM reaches the forge at its services-hosts address, which is not the gateway, and
# the forge still answers there.
forge_addr="$(getent hosts forge.home.arpa | awk 'NR == 1 { print $1 }')" \
  || fail "forge.home.arpa does not resolve"
[ -n "$forge_addr" ] || fail "forge.home.arpa does not resolve"
[ "$forge_addr" != "$gateway" ] || fail "forge.home.arpa resolves to the gateway (${gateway})"
code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 http://forge.home.arpa:3300/)" \
  || fail "the forge did not answer at forge.home.arpa:3300"
case "$code" in
  200 | 303) ;;
  *) fail "the forge answered forge.home.arpa:3300 with HTTP ${code}" ;;
esac

echo "test_host_access: all checks passed"
