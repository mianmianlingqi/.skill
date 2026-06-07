# Codex Custom Skills

This repository stores portable Codex skills.

## Layout

- `skills/`: skill directories. Each skill must contain `SKILL.md`.
- `scripts/install-links.ps1`: installs skills into the local Codex skills directory using Windows junctions.
- `scripts/sync-skills.ps1`: pulls this repository and refreshes local links.

## Install

Run from this repository:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\install-links.ps1
```

By default, the script links each directory under `skills/` into:

```text
C:\Users\<you>\.codex\skills
```

It skips `.system`, `backup`, and `_backup`.

## Sync

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\sync-skills.ps1
```

The sync script uses `git pull --ff-only`, so it stops instead of rewriting history or hiding conflicts.

## Safety Notes

Do not commit Codex auth/config files, API tokens, cookies, certificates, or private credentials.

