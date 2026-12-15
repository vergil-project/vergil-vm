# Troubleshooting

## Provisioning failures

If the VM fails during creation or the readiness probe times out,
the simplest fix is usually to destroy and recreate:

```bash
vrg-vm rebuild
```

If you need to diagnose the cause, check the named provisioning error
first — fatal provisioning failures record a one-line explanation (for
example, which declared package has no installation candidate on the
VM's architecture):

```bash
limactl shell vergil -- cat /etc/vergil/provision-error
```

For anything it doesn't explain, fall back to the full cloud-init
provisioning log inside the VM:

```bash
limactl shell vergil -- cat /var/log/cloud-init-output.log
```

Common causes:

- **Network issues** — provisioning downloads packages from apt repos,
  GitHub, NodeSource, and npm
- **Disk space** — a full host disk prevents the VM image from
  expanding. Check with `df -h`.
- **Lima version** — the template requires Lima 2.0+. Check with
  `limactl --version` or `vrg-host status`, and upgrade with
  `vrg-host upgrade lima` (see the
  [`vrg-host` reference](https://vergil-project.github.io/vergil-tooling/dev/reference/dev/host/)).

### Host-access script failure (Lima)

The Lima template's host-access step limits what the VM can open on the host
gateway (see [Host Gateway Access](../architecture/decisions/host-gateway-access.md)).
If it fails, provisioning fails and `/etc/vergil/provision-error` names the
cause, prefixed `ERROR: host access:`. Common causes:

- **`nft is not installed`** — the guest has no `nft` command.
- **`the VM has no IPv4 default route`** — there is no gateway to limit. Check
  the route with `limactl shell vergil -- ip -4 route show default`.
- **`vergil-host-access.service failed to load the rules`** — the unit could
  not load the nftables table. Read its log:

```bash
limactl shell vergil -- journalctl -u vergil-host-access.service
```

The failed step also fails the readiness probe. After fixing the cause,
rebuild the VM:

```bash
vrg-vm rebuild
```

### `fj` install failure (Lima)

The `fj` client is installed by the `vergil-fj-install` step of Lima agent
VMs. Its cause is recorded in `/etc/vergil/provision-error`, prefixed
`ERROR: fj install:`:

- **`the pinned release is arm64 only`** — the guest is not arm64 (aarch64).
  Check with `limactl shell vergil -- uname -m`; the install needs an arm64
  guest.
- **`could not download`** — the guest could not fetch the release asset from
  Codeberg. Check the network, then rebuild.
- **`does not match the pinned SHA-256`** — the downloaded asset is not the
  pinned release. Do not work around the check; report it, since the pinned
  value is in the template.
- **`the installed fj does not run`** — the binary was installed but
  `fj version` fails. Check with:

```bash
limactl shell vergil -- fj version
```

After fixing the cause, rebuild the VM:

```bash
vrg-vm rebuild
```

## Readiness probe timeout

The readiness probe waits up to 30 minutes for provisioning to finish
cleanly (cloud-init `status: done`) and for `gh`, `uv`, `claude`, and
containerd. A recorded provisioning failure (`/etc/vergil/provision-error`,
or cloud-init `status: error`) can never recover, so the probe stops
waiting for tools that are never coming and the start is guaranteed to
fail rather than report a ready VM that lacks its declared toolchain.
If it times out, rebuild the VM:

```bash
vrg-vm rebuild
```

To diagnose before rebuilding, check for a recorded provisioning error
(see above), then shell into the VM and check provisioning state and
which tools are missing:

```bash
limactl shell vergil -- cloud-init status
limactl shell vergil -- which gh uv claude
limactl shell vergil -- pgrep -f containerd
```

The most common cause is a slow or interrupted npm install of Claude
Code.

## Credential issues

Credentials are injected automatically by `vrg-vm create` and
refreshed on each `vrg-vm start` or `vrg-vm session`. If credential
issues arise, restarting the VM re-injects them:

```bash
vrg-vm restart
```

If problems persist, rebuild the VM entirely:

```bash
vrg-vm rebuild
```

## Containerd not starting

Containerd runs as a rootless user service. To check its status:

```bash
limactl shell vergil -- systemctl --user status containerd
```

If it is not running, restart the VM:

```bash
vrg-vm restart
```

To verify containerd works:

```bash
limactl shell vergil -- nerdctl run --rm alpine echo hello
```

## Mount issues

The projects mount uses path preservation — the host's `projects_dir`
is mounted at the same absolute path inside the VM. Common issues:

- **Relative path** — `projects_dir` in identities.toml must be an
  absolute path (e.g., `/Users/you/dev/projects`, not `~/projects`)
- **Path does not exist** — the host directory must exist before VM
  creation
- **Permission denied** — Lima needs read/write access to the host
  directory

To check the current mount configuration:

```bash
limactl list --json | jq '.[].config.mounts'
```

If the mount path is wrong, rebuild with the corrected `projects_dir`
in identities.toml:

```bash
vrg-vm rebuild
```
