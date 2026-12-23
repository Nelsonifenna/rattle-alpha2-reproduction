# Rattle alpha.2 independent reproduction

This repository records an independent reproduction of Ever Guild Rattle release 1.0.0-alpha.2 on a clean GitHub hosted Linux runner.

The workflow pins the release tag, verifies the installer hash recorded before execution, installs into an isolated prefix, records the environment, and uploads the evidence as a workflow artifact.

Target:

- Repository: ever-guild/rattle
- Release: 1.0.0-alpha.2
- Commit: b49407d
- Runner: Ubuntu 24.04, x86-64

The aim is evidence first: exact commands, exit codes, results, skipped checks, and friction found by a new contributor following public documentation.
