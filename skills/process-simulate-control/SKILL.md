---
name: process-simulate-control
description: Use the local `psim` CLI and Siemens Tecnomatix Process Simulate official .NET API bridge to inspect or automate Process Simulate. Trigger when Codex needs to get current project information, read roots/resources/selection, check bridge health, build or install the Process Simulate API bridge, or plan safe write operations such as signal, PLC connection, operation, or kinematics edits through official APIs instead of desktop clicking.
---

# Process Simulate Control

## Start Here

Prefer the official API CLI over UI automation:

```powershell
powershell -ExecutionPolicy Bypass -File "C:\Users\35928\.local\bin\psim.ps1" --json doctor
```

If that wrapper is missing, use the source CLI:

```powershell
powershell -ExecutionPolicy Bypass -File "A:\工业学习档案\tools\psim-cli\psim.ps1" --json doctor
```

## Workflow

1. Run `doctor` first.
2. If `bridgeBuilt=false`, run `bridge build`.
3. If `bridgeInstalled=false`, run `bridge install --apply`.
4. If `bridgeReachable=false`, tell the user to restart Process Simulate so `PsimCliBridge.dll` can load.
5. After the bridge is reachable, use read commands before any write operation.

## Read Commands

```powershell
psim.ps1 --json project info
psim.ps1 --json objects roots
psim.ps1 --json api get /selection
```

The bridge listens on `http://127.0.0.1:17616/` and currently exposes read-only endpoints:

- `/doctor`
- `/project`
- `/objects/roots`
- `/selection`

## Build And Install

```powershell
powershell -ExecutionPolicy Bypass -File "A:\工业学习档案\tools\psim-cli\psim.ps1" --json bridge build
powershell -ExecutionPolicy Bypass -File "A:\工业学习档案\tools\psim-cli\psim.ps1" --json bridge install --apply
```

The bridge is copied to:

```text
A:\software\CD16.1.2_Tecnomatix\Tecnomatix_16.1.2\eMPower\DotNetCommands\PsimCliBridge.dll
```

## Safety Rules

- Treat signal, kinematic, PLC connection, and operation edits as write operations.
- Do not add live write endpoints without a dry-run or explicit `--apply` style guard.
- Before modifying a `.psz` project or Process Simulate installation files, create a timestamped backup.
- Use UI automation only as a fallback for locating controls or starting the bridge manually.
