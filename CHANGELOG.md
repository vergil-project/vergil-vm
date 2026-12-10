# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/)
and this project adheres to [Semantic Versioning](https://semver.org/).

## [2.1.61] - 2026-12-10

### Bug fixes

- let the guest's SSH replies to the gateway pass on untracked connections (#498)
- drop the unneeded forge-port allowance to the gateway (#499)

## [2.1.60] - 2026-12-10

### Features

- limit the agent VM's access to the host gateway (#491) (#492)

## [2.1.59] - 2026-12-09

### Bug fixes

- apply the search-domain drop-in after D-Bus is up; check fj with 'fj version' (#487)

## [2.1.58] - 2026-12-09

### CI

- drop the run-codeql opt-out from the security job (#476)

### Chores

- repo hook
- sync the managed files with the released templates (#482)

### Documentation

- add the Mermaid fence and pinned runtime to the docs site (#475)
- align main.html with the reference layout (#480)

### Features

- install the pinned forgejo-cli (fj) client on Lima agent VMs (#477)

## [2.1.57] - 2026-12-07

### Bug fixes

- raise the Lima floor to 2.3.1 and drop the host DHCP search domain (#469)

### Chores

- sync the managed files with the released templates (#462)
- sync the managed files with the released templates (#463)

### Documentation

- link Sessions from the home page (#466) (#467)

## [2.1.56] - 2026-11-28

### CI

- read the automation App secrets from the automation environment (#452)

### Chores

- sync the managed files with the released templates (#451)
- sync the managed files with the released templates (#456)
- sync the managed files with the released templates (#457)
- sync the managed files with the released templates (#458)

### Features

- the daily agent audit (#455)

## [2.1.55] - 2026-11-23

### CI

- stop granting actions: read to the security job (#443)
- pass the App secrets to the shared docs workflows (#446)

### Documentation

- state the boot and Lima disk defaults and the non-login PATH guarantee (#439)
- state a single 100 GiB default Lima disk for shared and dedicated VMs (#441)

### Features

- double the agent template's default disk to 100 GiB (#445)

## [2.1.54] - 2026-11-19

### CI

- pass the automation App secrets to the release (#431)

### Documentation

- name Python 3.15 in the injection step and rewrap the series test header (#426)

### Features

- use the vergil-tooling uv install rules (#432)
- double the default cloud VM boot disk to 60 GiB (#434)

## [2.1.53] - 2026-11-17

### Build

- install vergil-tooling with --python 3.15 (#421)

### Chores

- sync the managed files with the released templates (#419)

## [2.1.52] - 2026-11-14

### Bug fixes

- ignore provisioner comments in test_base.sh rc checks and keep the host-check lists in step (#410)

### CI

- move the nightly ops cron to the 01:xx UTC hour (#415)

### Chores

- sync the managed .claude/settings.json (#406)
- sync the managed files with the released templates (#413)

### Documentation

- say the VMs are pinned to Ubuntu 24.04 and link the OS-usage table (#412)

## [2.1.51] - 2026-11-10

### Bug fixes

- provision buildkitd with the containerd worker in namespace default (#400) (#401)

## [2.1.50] - 2026-11-09

### Bug fixes

- run the template-generation, provision-manifest and rootless-userns checks in validate-custom (#375) (#388)
- install git explicitly on the agent VM (#389)
- clear the shellcheck findings across every *.sh file (#392)
- sync guard.sh with vergil-tooling's packaged hook guard shim (#393)
- pin agent VMs to Ubuntu 24.04 (#396)

### Chores

- repo hook

### Documentation

- sync the template's build/ exception line (#384)
- list make, socat and chrony in the agent VM's tool docs (#386)

## [2.1.49] - 2026-10-30

### Bug fixes

- fail the custom validator when tofu is missing instead of skipping (#366)

### Chores

- sync the vergil-managed .gitignore block (#370)
- sync the vergil-managed .gitignore block (#374)

### Documentation

- note that the custom validator runs in PR CI as quality / custom (#368)
- steering and settings sweep (epic 558) (#372)

### Features

- install make on the agent VM (#378)

## [2.1.48] - 2026-10-25

### Chores

- turn off Claude Code co-author attribution (#352)
- add the report-only dependabot.yml (#354)
- sync the vergil-managed .gitignore block (#358)
- stop tracking generated changelog/releases docs (#360)

### Documentation

- document IAP ingress prerequisites for SSH (#359)

## [2.1.47] - 2026-10-21

### Bug fixes

- seed racc before vagrant-libvirt so the plugin installs on Ruby 3.3 guests (#347)

## [2.1.46] - 2026-10-17

### Documentation

- describe the VM's external IP and correct the vmExternalIpAccess guidance (#342)

### Features

- open every port_forwards host port in the browse firewall (#341)

## [2.1.45] - 2026-10-16

### Documentation

- document the dependency-update hook and the vrg-vm-init series source (#337)

### Testing

- make the update-deps hook test hermetic to the Lima floor and NodeSource major (#336)

## [2.1.44] - 2026-10-16

### Chores

- land the 2.1.44 dependency update with a hermetic hook test (#330)

## [2.1.43] - 2026-10-16

### Documentation

- point host-setup pages at vrg-host for Lima, gcloud and OpenTofu upkeep (#319)

### Features

- add the dependency-update hook and read the vergil series in vrg-vm-init (#320)

## [2.1.42] - 2026-10-02

### Chores

- reconcile .gitignore to baseline + add ops.yml (#304) (#305)
- sync .gitignore to the canonical baseline (#307)
- sync the vergil-managed .gitignore block (#309)

### Documentation

- fix dead vergil-tooling doc links (#303)

### Features

- boot_disk_type variable on the vm modules (#312) (#313)

### Refactoring

- drop the hardcoded matrix inputs from ci.yml (#311)

## [2.1.41] - 2026-08-08

### Bug fixes

- reap idle relay connections with socat -T (#299)

### Documentation

- reflect bare-label --resume and --fork removal (#297)

## [2.1.40] - 2026-08-07

### Documentation

- rewrite session docs to the explicit-named model (epic .github#230) (#292)

## [2.1.39] - 2026-07-24

### Bug fixes

- drop secrets: inherit from cd.yml (no publish, needs no secrets) (#286)
- grant actions:read so CD starts with cd-release@v2.1 (#285)
- stop provisioning UV_PROJECT_ENVIRONMENT=.venv-host on agent VMs (#287)

## [2.1.38] - 2026-07-02

### CI

- add on: issues.closed caller for event-driven epic rollup (#275)

### Chores

- point plugin marketplace at main (single released channel, #45) (#273)
- relicense to MIT (#277)

## [2.1.37] - 2026-06-24

### Chores

- machine-validate Azure modules + pin provider locks (#265) (#266)

## [2.1.36] - 2026-06-24

### Features

- give off-platform VMs an external IP + open Grafana port 3000 for remote browser access (#261)

## [2.1.35] - 2026-06-24

### Features

- add Azure off-platform provider OpenTofu modules (#250) (#256)

## [2.1.34] - 2026-06-24

### Bug fixes

- enable unprivileged userns so rootless containerd starts on Ubuntu 24.04 (#252)

## [2.1.33] - 2026-06-23

### Bug fixes

- fail-fast + per-script logging in the cloud provision runcmd; trap the vagrant gem-install (#246)

### Features

- multiple VM instances per repo — design + vergil-vm name guard (#242) (#245)

## [2.1.32] - 2026-06-23

### Bug fixes

- hand the persistent volume to the VM user after mount (#238)

## [2.1.31] - 2026-06-23

### Bug fixes

- provision rootless containerd on the cloud backend (Lima's containerd:user analog) (#233)

## [2.1.30] - 2026-06-22

### Documentation

- document Cloud NAT egress and correct the private-VM (no public IP) model (#228)

## [2.1.29] - 2026-06-22

### Bug fixes

- name the volume disk <name>-data so it can't collide with the instance boot disk (#221) (#222)

## [2.1.28] - 2026-06-22

### Chores

- drop publish-modules job; off-platform fetches the v-tag archive now (#216) (#217)

## [2.1.27] - 2026-06-22

### Documentation

- GCP cloud-account setup guide (#204) (#210)

### Features

- default interactive shells to a separate .venv-host uv env (#206)
- IAP-based access for the GCP vm module (#207) (#211)
- publish opentofu modules as release asset, drop prevent_destroy (#212)

## [2.1.26] - 2026-06-20

### Features

- backend-neutral provisioning + GCP OpenTofu modules (#199) (#200)

## [2.1.25] - 2026-06-19

### Bug fixes

- recover relay on its own when the downstream restarts (#193)

### Chores

- pin vergil-marketplace ref to v2.1 (#195)

## [2.1.24] - 2026-06-15

### Features

- chrony + makestep, serve NTP to nested guests (#187) (#188)

## [2.1.23] - 2026-06-13

### Bug fixes

- make heavy provisioning first-boot-only, stop wiping apt cache (#177) (#182)

## [2.1.22] - 2026-06-13

### Bug fixes

- make vagrant plugin install idempotent and non-fatal (#177) (#178)

## [2.1.21] - 2026-06-12

### Features

- add port_forwards relay knob (#170) (#172)
- generic zsh interactive defaults (#171) (#173)

## [2.1.20] - 2026-06-11

### Bug fixes

- keep two-line prompt on one YAML line; use $ prompt char (#163) (#164)

## [2.1.19] - 2026-06-10

### Bug fixes

- bump ci-docs reusable workflow from v2.0 to v2.1 (#159)

## [2.1.18] - 2026-06-09

### Features

- identity-aware two-line interactive prompt (#154)

## [2.1.17] - 2026-06-08

### Bug fixes

- export VRG_IDENTITY_MODE from ~/.zshenv, not ~/.bashrc (#149)

## [2.1.16] - 2026-06-06

### Bug fixes

- grant actions: read to the security job (#144)

## [2.1.15] - 2026-06-06

### Bug fixes

- add Lima user to libvirt/kvm groups for libvirt-stack profiles (#138)

## [2.1.14] - 2026-06-05

### Bug fixes

- loud extra-package failures and template-owned vagrant (#130) (#133)

### Features

- per-profile nested-virtualization knob (#131) (#132)

## [2.1.13] - 2026-06-05

### Chores

- replace raw limactl references with vrg-vm commands

## [2.1.12] - 2026-06-05

### CI

- add build-only docs verification job

## [2.1.11] - 2026-06-05

### Documentation

- design for guaranteeing buildkitd in the VM (#97)
- tighten buildkit build test after pushback (#97)

### Features

- provision and start rootless buildkit for nerdctl build (#97)

### Testing

- assert buildkit unit and end-to-end nerdctl build (#97)

## [2.1.10] - 2026-06-05

### Bug fixes

- disable Claude Code autoupdater via managed settings (#110)

### Chores

- migrate vergil dependency pins from v2.0 to v2.1

### Documentation

- amend VM profiles spec: list enumerates instances only (#111)

## [2.1.9] - 2026-06-04

### Features

- declarative apt_repos + vagrant_plugins provisioning; .vergil/ is scratch (#105)

## [2.1.8] - 2026-06-04

### Documentation

- add per-repo VM profiles design spec (#99)
- fold pushback resolutions into VM profiles spec (#99)
- add Plan 1 (spec foundation) for per-repo VM profiles (#99)
- add Plans 2 (lifecycle) and 3 (observability) for VM profiles (#99)
- apply alignment fixes to VM profile plans (#99)
- use vrg-validate as the per-task verification gate in plans (#99)

### Features

- layer profile packages, hook, and fingerprint at provision time (#99)

### Testing

- end-to-end profile build: package + hook + fingerprint (#99)

## [2.1.7] - 2026-06-01

### Bug fixes

- disable Claude Code background autoupdater (#85)

## [2.1.6] - 2026-05-31

### Bug fixes

- drop redundant template pre-validation
- make runner robust for user-service tests
- unbreak vergil and credentials tests on clean build
- resolve ~/.local/bin in non-login shells
- count only live timers in metrics
- parse identities.toml with tomllib, not host yq
- fail loud on mask/purge errors instead of swallowing them

### Documentation

- add stale-session lifecycle design
- refine stale-lifecycle design after pushback review
- deterministic session naming design (#73)
- finalize session-naming detection design after live re-inspection
- add comprehensive vrg-vm session user guide
- add VM service-surface minimization design
- add before/after footprint metrics to minimization design
- incorporate pushback review into minimization design
- reserve in-VM egress-filtering path in minimization design
- add VM service-surface minimization implementation plan
- align plan and spec after alignment review
- mark service-surface minimization implemented

### Features

- add shared in-guest inventory snippet
- add audit-services.sh inventory dump
- add vm-metrics.sh footprint snapshot
- minimize systemd service surface

### Testing

- add service-surface regression test

## [2.1.5] - 2026-05-29

### Bug fixes

- add language specifier to fenced code block in credential injection ADR
- disable logind VT management to stop 100% CPU busy-loop

### Documentation

- add design spec and implementation plan for site documentation
- add site infrastructure, nav structure, and release boilerplate
- write home page with ecosystem context and component overview
- write getting started guide with VM creation and credential setup
- write architecture overview with provisioning pipeline and credential model
- write VM isolation model design decision
- write credential injection design decision
- write build and test operations guide
- write resource tuning operations guide
- write troubleshooting guide
- fill in README overview section
- rewrite home page with sandbox framing, protection pillars, and corral credit
- rewrite getting started with vrg-vm commands, correct identity naming, and proper step order
- update overview with sandbox framing
- third iteration of site documentation refinements
- clarify why uv is in Stage 2 (per-user install path)
- fourth iteration — table formatting, version cleanup, vrg-vm commands

## [2.1.2] - 2026-05-28

### Bug fixes

- restructure readiness probe with 30-minute combined timeout
- replace language: base with container-suffix: base

### Chores

- bump version to 2.1.1
- add hook guard shim, update CLAUDE.md template, fix settings.json
- remove legacy .githooks/pre-commit
- remove primary-language from vergil.toml

### Documentation

- add VM resource sizing design spec and implementation plan
- add environment indicator design spec
- add environment indicator implementation plan
- add design spec and implementation plan for terminal env forwarding

### Features

- update resource defaults and document override mechanism
- accept terminal env vars for keyboard protocol detection

### Testing

- add acceptance test for terminal env AcceptEnv config

## [2.1.0] - 2026-05-22

### Bug fixes

- add run-codeql false, container-suffix/tag for audit and test jobs, and Table of Contents to README
- remove container-tag from audit and test jobs (not an accepted input)
- add missing release job to cd.yml
- remove audit and test jobs not required for shell repos
- add PATH to readiness probe for user-installed tools
- remove Go template syntax, make projects mount required
- move Claude Code install to system provisioning block

### Chores

- step 3 - vergil.toml
- step 4 - config files
- step 5 - CI/CD workflows
- step 6 - docs site
- add VERSION file (2.1.0) to bootstrap version tracking
- directory structure and Lima-specific gitignore

### Features

- Lima VM template for vergil-agent
- build script for VM creation and testing
- parameterized /projects mount point
- install Node.js and Claude Code in VM template
- credential provisioning via vrg-vm-init

### Testing

- VM acceptance test suite
