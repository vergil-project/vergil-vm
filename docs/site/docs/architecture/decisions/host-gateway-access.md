# Host Gateway Access

The Lima agent VM limits what it can open on the host's gateway address to
what it needs. This page records what the rule allows and why.

**Issue:** [#491](https://github.com/vergil-project/vergil-vm/issues/491)

## Problem

Lima's user-mode gateway (`host.lima.internal`) forwards connections from the
VM to the host. By default the VM can open a connection to any port the host
serves there, which is more than an agent VM needs.

## Decision

`templates/lima/host-access.sh` installs an nftables table,
`inet vergil_host_access`, in the Lima agent template. It drops new TCP and UDP
connections to the gateway address, in the output and forward chains, except
the ones below. ICMP is not limited.

The VM's SSH replies to the gateway on port 22 pass in the output chain, by
port and whatever their tracking state. Lima's own SSH connection is opened
before connection tracking is on, so the VM's replies on it are not tracked and
would otherwise be dropped. The rule accepts only non-SYN packets, so a new
connection from the VM to the gateway's port 22 is still dropped.

| Allowed to the gateway | Why |
| --- | --- |
| UDP and TCP 53 | DNS: the VM's resolver forwards to the gateway. |
| UDP 67 | DHCP: a lease renewal goes to the gateway. |
| TCP, each declared `port_forwards` target port | `80-port-forwards.sh` relays a declared port to its target, which may be on the gateway. |
| TCP source port 22, non-SYN, output chain only | The VM's replies on Lima's own SSH connection, which is opened before connection tracking is on. A new connection to the gateway's port 22 is still dropped. |

The gateway address is the VM's IPv4 default route, so the rule follows the
network the VM runs on.

The forge's port is not among the gateway allowances. An earlier allowance for
it was dropped in #499, because the forge is not reached through the gateway: it
is reached at the address `forge.home.arpa` maps to in the VM's `/etc/hosts`.
Do not look for the forge in the table above.

## How it is applied

- The script writes `/etc/vergil/host-access.nft` and
  `vergil-host-access.service` at provisioning, every boot, like the template's
  other system config.
- The unit loads the rules before the network comes up at every boot, so the
  rule is in place across a reboot and before provisioning runs.
- The table is replaced as a whole. The rest of the ruleset is not touched.
- A failure fails provisioning: the cause is written to
  `/etc/vergil/provision-error` and the readiness probe fails. Nothing falls
  back to an open gateway. The script checks the kernel's loaded rule, not only
  the file it wrote.

## Limits

A root user in the VM can remove the rule, so it is defence in depth, not a
boundary. A restriction on the host side of the gateway would not depend on the
VM.

## Checking it

- `tests/check-host-access.sh` runs the script against a scratch tree with its
  tools stubbed. It runs in `vrg-validate`.
- `tests/test_host_access.sh` runs in a built VM through `tests/run-tests.sh`.
