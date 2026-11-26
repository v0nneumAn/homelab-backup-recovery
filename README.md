# Homelab Backup & Recovery Artifacts

Hardened, illustrative artifacts from Jasper Hale's restore-tested backup architecture.

Read the full [Backup & Recovery case study](https://github.com/v0nneumAn/homelab/blob/main/case-studies/backup-recovery/README.md) for the full-root incident, Proxmox storage design, restic/SFTP access model, verification, and residual risk.

## Included artifacts

- `scripts/setup-restic-client.sh` — idempotent client provisioning with early precondition checks, a dedicated key, required host verification, and a restricted authorization ceremony.
- `scripts/restic-backup.sh` — standalone backup entry point using a private client config and explicit paths/tags/excludes.
- `examples/restic-client.conf` — reserved repository and backup-path examples.
- `examples/restic-backup.service` and `.timer` — oneshot service and daily persistent timer.
- `examples/ssh-config.example` — required `StrictHostKeyChecking yes` and `UserKnownHostsFile`.
- `examples/README.md` — private substitutions, host verification, restricted authorization, and restore-test requirements.

These are derived and hardened artifacts, not copies of production configuration or backup data.

## Security boundaries

This repository contains no:

- restic password contents or production credentials;
- private keys, production public keys, or real host keys;
- real hostnames, addresses, repository identifiers, or backup paths;
- production archives or a restorable backup image;
- active offsite/secondary-copy claim.

Host verification is never bypassed. The provisioner requires a pre-pinned host key and uses `StrictHostKeyChecking yes`. Authorization guidance requires `restrict`, and old client enrollments are removed only after real replacement verification.

The public case study explicitly documents shared-host/shared-array, no-active-mirror, offsite, RAID-cache, application-consistency, and password-availability limitations.

## Repository layout

```text
scripts/
  setup-restic-client.sh
  restic-backup.sh
examples/
  README.md
  restic-client.conf
  restic-backup.service
  restic-backup.timer
  ssh-config.example
```

## Verification

Check both scripts:

```bash
bash -n scripts/setup-restic-client.sh scripts/restic-backup.sh
shellcheck scripts/setup-restic-client.sh scripts/restic-backup.sh
```

If available, validate the example units without starting them:

```bash
systemd-analyze verify examples/restic-backup.service examples/restic-backup.timer
```

The publication workflow also checks that:

- the provisioner rejects a non-root invocation before changing the client;
- the backup script invokes a fake restic binary with the expected repository, password-file environment, tag, both example paths, and cache/venv/node_modules exclusions;
- no private host trust or credential material is present;
- no real repository is contacted by verification.

These checks prove invocation behavior only. They are not a real backup or restore test. A real deployment requires private preconditions, a restricted authorization ceremony, and a reviewed restore test.

## Related links

- [Full case study](https://github.com/v0nneumAn/homelab/blob/main/case-studies/backup-recovery/README.md)
- [Incident investigations](https://github.com/v0nneumAn/homelab/blob/main/case-studies/backup-recovery/incidents.md)
- [Verification and residual risk](https://github.com/v0nneumAn/homelab/blob/main/case-studies/backup-recovery/verification.md)
- [Portfolio project](https://jasper.devsnull.net/projects/backup-recovery)
- [Homelab case-study index](https://github.com/v0nneumAn/homelab)
