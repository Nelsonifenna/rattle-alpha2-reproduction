# Rattle alpha.2 independent reproduction

Independent reproduction of Ever Guild Rattle release 1.0.0-alpha.2 on a clean GitHub hosted Linux runner, by Nelsonifenna.

Result: install, starter build and run, EVAA check and replay, net-only negative control, restore, and saved failure replay all recorded with exact exit codes. See REPORT.md for the full evidence, friction found, and skipped checks.

Final clean run: https://github.com/Nelsonifenna/rattle-alpha2-reproduction/actions/runs/51486394364

Target:

- Repository: ever-guild/rattle
- Release: 1.0.0-alpha.2
- Commit: b49407d
- Runner: Ubuntu 24.04, x86-64, AVX2, 4 CPUs, 15 GiB RAM
- Prerequisites found: Node.js 24, Acton 1.2.1, Bazel

The workflow pins the release tag, verifies the installer hash recorded before execution, installs into an isolated prefix, records the environment, and uploads the evidence as a workflow artifact.
