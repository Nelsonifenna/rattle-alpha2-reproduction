# Rattle 1.0.0-alpha.2 independent reproduction report

Author: Nelsonifenna
Date: 24 December 2026 UTC
Target: ever-guild/rattle release 1.0.0-alpha.2, commit b49407d
Final clean run: https://github.com/Nelsonifenna/rattle-alpha2-reproduction/actions/runs/51486394364
Final script commit: 97f96b51880470740fa2eeeae75a8482ddf716da

## Objective

Check whether a new contributor can install the published alpha.2 release in a clean Linux environment, build and run the starter, run the EVAA reconciliation check and replay, deliberately weaken the reconciliation rule to a net-only comparison, restore the original rule, and replay the saved failure. Public documentation and the generated EVAA lab were the guide. No compiler, proof logic, language semantics, public interface, or trusted base change was attempted.

## Environment

- GitHub hosted Ubuntu 24.04.5 LTS runner, x86-64, AVX2 present
- 4 CPUs, 15 GiB RAM
- Node.js v24.22.3
- Bazel 9.4.0
- Git 2.56.1, GitHub CLI 2.106.0, Python 3.12.3, GCC 13.3.0
- Acton 1.2.1, pinned from the official ton-blockchain release
- Isolated HOME and install prefix under the runner temporary directory
- Installer SHA-256 checked before execution: b51f8b3b711352f59491229710b8d11387a870c81abe3f19713acdd96af0ed24

## Results

| Step | Command | Exit | Result |
| --- | --- | ---: | --- |
| Install | installer with tag 1.0.0-alpha.2 and isolated prefix | 0 | Installed |
| Starter build | bazel build //:program | 0 | Passed, 553 seconds in the recorded run |
| Starter run | bazel run //:program | 0 | Passed |
| EVAA lab | rattle-tolk new evaa-lab --template evaa | 0 | Created |
| EVAA check | rattle-tolk check --json | 0 | Status pass, modelProof proved, traceCheck matched, 2 steps |
| EVAA replay | rattle-tolk replay .rattle-tolk/runs/latest/bundle.json --case positions --json | 0 | Status pass, reproduced true, no mismatches |
| Net-only check | same check after weakening the rule | 4 | STATE_MISMATCH at /audit/consistent, expected false, actual true |
| Net-only replay | same replay on the negative bundle | 4 | Same mismatch reproduced |
| Restored check | original component rule restored, then check | 0 | Passed |
| Restored replay | replay latest bundle | 0 | Passed |
| Saved failure replay | replay the saved negative bundle at its original run path after restore | 4 | Failure reproduced |

Tolk equivalence remained not-proved in the check output. This report does not claim full Tolk equivalence, EVAA contract correctness, or evidence of a real incident. The second snapshot and the net-only rule are deliberate controls.

### Generated EVAA lab run

- Working directory: the generated `evaa-lab` directory. Command: `rattle-tolk check --json`. Result: the positive check passed, and the negative check after weakening the rule exited 4.
- Working directory: the generated `evaa-lab` directory. Command: `rattle-tolk replay .rattle-tolk/runs/latest/bundle.json --case positions --json`. Result: the positive replay passed, the negative replay exited 4, and replaying the saved failure at its original run path after restoring the rule exited 4.

### Bundled research copy run

- Context: the bundled research copy, not the generated lab and not the README script. This report does not document its exact working directory or commands, so none are stated here. Result in that context: check exit 3 and replay exit 5. Those numbers do not apply to the generated lab above, where the negative check and negative replay both exit 4.

## What the EVAA case shows

The first snapshot agrees on both components: supplied 254 and borrowed 1.
The second snapshot differs on both components: pool supply 255 and pool borrow 2, while the user side stays supplied 254 and borrowed 1.
The component rule flags the second snapshot. A net-only rule misses it because both sides net to 253. The checker caught that weakened rule at /audit/consistent, and replay reproduced the saved failure after the original rule was restored.

## Friction found

1. Prerequisites stopped the first clean attempts. With the runner default Node.js, EVAA commands failed with NODE_VERSION, Expected Node.js 24, exit 5. With Node.js 24 in place, check failed with ACTON_VERSION, Expected the pinned Acton executable, exit 5. Installing Node.js 24 and pinned Acton 1.2.1 cleared both. A short prerequisite list before the EVAA commands would save a new contributor two failed runs: Linux x86-64 with AVX2, Node.js 24, Acton 1.2.1, Bazel, and enough memory and disk for the starter build.
2. Correction, 24 December 2026: the generated EVAA README already checks exit 4 for test and exit 4 for replay. An earlier version of this report claimed its script tested for check exit 3 and replay exit 5. Those numbers came from a separate bundled research copy run and were conflated with the README script. That claim is withdrawn. In this reproduction both negative check and negative replay exited 4, and saved failure replay also exited 4, matching the README.
3. Copying bundle.json alone to another directory breaks replay with BUNDLE_INTEGRITY, Incomplete or altered bundle, exit 5. Replaying the same saved bundle at its original run path works and exits 4. If bundles are meant to be shared as evidence, the sharing unit and integrity rules need one clear sentence in the docs.
4. First build time is material. The starter build took 553 seconds and the EVAA check took 560 seconds in the recorded run. That is acceptable for a proof tool, but a time expectation in the quickstart would help contributors plan CI timeouts.

## Skipped checks

- Optional FunC reference comparison in the generated lab was not run.
- Acton test with the reconcile filter was not run separately. The rattle-tolk check exercised the Acton build and compare path.
- Unauthenticated installer behaviour was not confirmed end to end, so no claim is made about late GitHub CLI sign-in failure.
- No production contract, private key, real funds, or untrusted code was used.

## Recommendation

Alpha.2 reproduces cleanly once Node.js 24 and Acton 1.2.1 are present. The smallest evidence-led follow-up is a focused documentation and regression fix: link prerequisites before the first EVAA lab command, note that the first check also verifies the standard library and can take several minutes, explain that bundle.json indexes files in its run directory and replay needs the matching local model, and add one regression that replays the saved failure runId after the restored contract passes. That change touches no proof logic or trusted base. It was opened as https://github.com/ever-guild/rattle/pull/57 after maintainer direction on issue 19.

## Evidence runs

- Install and discovery: https://github.com/Nelsonifenna/rattle-alpha2-reproduction/actions/runs/51459775418
- Starter pass, EVAA blocked by Node.js version: https://github.com/Nelsonifenna/rattle-alpha2-reproduction/actions/runs/51466671379
- Node.js 24 in place, EVAA blocked by missing Acton: https://github.com/Nelsonifenna/rattle-alpha2-reproduction/actions/runs/51469686037
- EVAA check and replay pass: https://github.com/Nelsonifenna/rattle-alpha2-reproduction/actions/runs/51479084307
- Negative control and restore: https://github.com/Nelsonifenna/rattle-alpha2-reproduction/actions/runs/51482754143
- Final clean run with saved failure replay: https://github.com/Nelsonifenna/rattle-alpha2-reproduction/actions/runs/51486394364
