# Architecture

## VM Anatomy

Each Vergil identity VM is a full Ubuntu 24.04 virtual machine managed
by [Lima](https://lima-vm.io/). Lima wraps QEMU to run the guest OS and
provides transparent SSH access from the host.

The Ubuntu release is pinned in `templates/agent.yaml.skel`, and a VM
takes its OS when it is created: `vrg-vm rebuild` moves an existing VM
to the template's OS, and `vrg-vm update` does not change it. The
vergil-containers [OS usage
table](https://vergil-project.github.io/vergil-containers/latest/operations/os-usage/)
lists the OS of the Lima, Azure and GCP VMs alongside every other OS
choice in the fleet, and why each was made.

The host's projects directory is mounted with **path preservation** —
the same absolute path used on the host exists inside the VM. This
means session data, memory files, and project paths are transparently
usable both inside the VM and on the host without translation.

```text
┌───────────────────────────────────────────────────┐
│  Host (macOS)                                     │
│                                                   │
│  vrg-vm ──SSH──►  ┌───────────────────────────┐   │
│                   │  Ubuntu 24.04 Guest        │   │
│                   │                            │   │
│  ~/dev/projects   │  ~/dev/projects (mount)    │   │
│       ◄──────────►│                            │   │
│                   │  containerd (rootless)     │   │
│                   │  gh, uv, claude, ...       │   │
│                   └───────────────────────────┘   │
└───────────────────────────────────────────────────┘
```

Rootless containerd runs as a user service inside the VM, allowing
agents to pull and run containers without root privileges. See
[VM Isolation Model](decisions/vm-isolation-model.md) for the design
rationale.

## Provisioning Pipeline

The VM template (`templates/agent.yaml`) defines a four-stage pipeline
that runs when a VM is created.

> **`templates/agent.yaml` is generated — do not hand-edit it.** The
> provisioning logic lives in backend-neutral scripts under
> `templates/provision/*.sh`, and `scripts/build-template.sh` assembles
> `agent.yaml` from the hand-authored skeleton `templates/agent.yaml.skel`
> (which owns the Lima structure plus a `mode: boot` writer for
> `/etc/vergil/provision.env`) by expanding `@@INCLUDE@@` markers. Edit the
> provision scripts or the skeleton, run `scripts/build-template.sh`, and
> commit the regenerated `agent.yaml`; `scripts/build.sh` and
> `tests/check-template-generation.sh` fail on a stale copy. The scripts read
> their inputs from `provision.env` (shell variables, not Lima `{{…}}`
> templating) and each declares a `# vergil-provision:` context/cadence
> manifest, so the **same** scripts drive the off-platform cloud-init backend
> (vergil-vm #199).

### Stage 1: System provisioning (root)

Installs OS packages and development tools:

| Tool | Source | Purpose | Dependency hook |
| ---- | ------ | ------- | --------------- |
| curl, wget, unzip | apt | File downloads and extraction | — |
| jq | apt | JSON processing | — |
| ripgrep | apt | Fast code search | — |
| fzf | apt | Fuzzy finder | — |
| zsh, vim, tmux, nano | apt | Shell and editors | — |
| python3, python3-venv | apt | Python runtime | — |
| make | apt | Runs repos' Makefile checks, such as paad's `make test` | — |
| socat | apt | Port-forward relay proxy | — |
| chrony | apt | Time sync and NTP for nested libvirt guests | — |
| git | apt | Version control | — |
| gh | GitHub CLI apt repo | GitHub API and workflows | — |
| Node.js 22 | NodeSource apt repo (`setup_22.x`) | Runtime for Claude Code | Reports a newer LTS major |
| yq | GitHub releases binary | YAML processing | — |
| Claude Code | npm global install | AI-assisted development | — |
| nerdctl-full (containerd, nerdctl, buildkit) | Lima's bundle on Lima; pinned `NERDCTL_VERSION` GitHub release on off-platform cloud VMs | Rootless containers | Bumps the cloud pin within its major; reports a newer major |
| fj (forgejo-cli v0.7.0) | Codeberg release tarball, Lima only | Forgejo forge client | — |

The last column shows what the [dependency-update
hook](../operations/dependency-updates.md) does at the end of each release.
Two more pins sit outside the guest: the Lima version floor
(`minimumLimaVersion` in `templates/agent.yaml.skel`), which the hook reports
when Lima has a newer major, and the OpenTofu providers (`hashicorp/google`,
`hashicorp/azurerm`) used by the off-platform modules, which the hook bumps
within their `~>` ranges.

Also configures:

- zsh as the default shell for the Lima user
- `~/.local/bin` at the front of `PATH` in `/etc/environment`
  (`templates/provision/15-environment.sh`). pam_env reads that file for
  every SSH session, so a non-login remote command (`limactl shell`,
  `gcloud compute ssh --command`, `ssh <host> <cmd>`) finds the
  uv-installed `uv` and `vrg-*` commands with no shell rc file. The
  vergil-tooling install relies on this.
- sshd drop-in to accept terminal environment variables (see
  [SSH Terminal Forwarding](#ssh-terminal-environment-forwarding))
- the Lima-only `vergil-host-access.service` unit, which loads the nftables
  table `inet vergil_host_access` at every boot, before the network starts.
  The table limits what the VM can open on the host gateway address (see
  [Host Gateway Access](decisions/host-gateway-access.md))

The `fj` row is installed by the `# vergil-fj-install` entry of
`templates/agent.yaml.skel`, which runs only in Lima agent VMs; the cloud
backend does not get `fj`. The entry downloads the release asset
`forgejo-cli-aarch64-linux.tar.gz` from
`https://codeberg.org/forgejo-contrib/forgejo-cli/releases/download/v0.7.0/forgejo-cli-aarch64-linux.tar.gz`,
checks its SHA-256 against the value pinned in the template, and installs the
`fj` binary to `/usr/local/bin`. The release is an arm64 binary, so the entry
fails provisioning on a non-arm64 (non-aarch64) Lima guest, with the cause
recorded in `/etc/vergil/provision-error`. Its check is `fj version`, because
v0.7.0 has no `--version`. How forge identities get a forge credential for `fj`
is covered in [Credential Injection](decisions/credential-injection.md).

Forge identities' Lima VMs join the shared `user-v2` network, which `vrg-vm`
creates and attaches, not the template (see
[Account Setup](https://vergil-project.github.io/vergil-tooling/dev/guides/account-setup/),
section "The local forge"). The gateway address that the host-access rules
limit follows that network, because it is the VM's IPv4 default-route next hop.

### Stage 2: User provisioning (lima user)

- Installs [uv](https://docs.astral.sh/uv/) into `~/.local/bin`
  (per-user install, hence Stage 2 rather than Stage 1)
- Creates a minimal `.zshrc` with PATH, history, and prompt configuration

### Stage 3: Readiness probe

Waits up to 30 minutes for all of the following:

- `gh` command available
- `uv` command available
- `claude` command available
- containerd process running

The VM reports ready only after all four conditions are met.

### Stage 4: Credential injection (automated)

Executed automatically by `vrg-vm create` after the VM passes its
readiness probe. This stage is separate in the code because credentials
are identity-specific — the template remains generic and reusable across
identities. See [Credential Injection](decisions/credential-injection.md)
for the design rationale.

The injection step:

1. Reads GitHub App credentials from `~/.config/vergil/identities.toml`
2. Injects `app.pem` and `app.env` into `~/.config/vergil/` inside the
   VM (mode 600)
3. Configures git to rewrite `git@github.com:` URLs to HTTPS
4. Runs a verification check (5 assertions)

`vrg-vm create` then installs vergil-tooling with uv into `~/.local/bin`,
in its `tooling` stage. The injection step installs none.

## Credential Model

Vergil uses GitHub App authentication. Each identity corresponds to a
GitHub App with fine-grained repository permissions.

**Credentials at rest** (inside the VM):

| File | Contents | Permissions |
| ---- | -------- | ----------- |
| `~/.config/vergil/app.pem` | GitHub App private key | 600 |
| `~/.config/vergil/app.env` | `APP_ID=<id>` | 600 |

**Token acquisition** happens dynamically at runtime. The `vrg-git` and
`vrg-gh` wrappers (provided by vergil-tooling) mint short-lived
installation tokens from the App private key on each invocation. No
long-lived tokens are stored.

The git HTTPS rewrite (`url."https://github.com/".insteadOf
"git@github.com:"`) ensures all git operations go through HTTPS, where
the credential helper can inject the installation token.

## SSH Terminal Environment Forwarding

When agents access VMs over SSH, the terminal's keyboard protocol
capabilities are normally lost. The VM's sshd is configured with a
drop-in at `/etc/ssh/sshd_config.d/10-acceptenv-terminal.conf` that
accepts three environment variables:

| Variable | Purpose |
| -------- | ------- |
| `COLORTERM` | Terminal color capability |
| `TERM_PROGRAM` | Terminal application name |
| `TERM_PROGRAM_VERSION` | Terminal version |

This allows Claude Code to detect keyboard protocol support
(shift+enter, alt+enter) when accessed over SSH from a capable
terminal. The client side (`SendEnv`) is configured by vergil-tooling's
`vrg-vm session` command.
