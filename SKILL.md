---
name: pinme-deploy
description: >
  Manage and deploy static sites and full-stack projects to PinMe via its CLI.
  Use when the user wants to publish a static build directory to IPFS, bind a
  PinMe/DNS domain, create/update/delete a PinMe Worker project, authenticate
  with an AppKey in restricted-network environments (where browser-based
  `pinme login` is blocked), or inspect wallet balance, bound domains, and
  upload history. Provides a set of cost-aware shell scripts that read the
  AppKey from the project `.env` / environment variables instead of hard-coding
  credentials.
---

# PinMe Deploy Toolkit

PinMe (CLI v2.x) publishes static content to IPFS and manages full-stack
projects (frontend + Worker backend + D1 database). In restricted networks the
browser login (`pinme login`) is blocked, so authentication relies on an
**AppKey** via `pinme set-appkey`, which talks to `pinme.dev` API and does not
require the official website page.

This skill is a set of **cost-aware shell scripts**. Prefer invoking the scripts
over raw `pinme` commands so that authentication, credential loading from `.env`,
and fee-confirmation guards are applied consistently.

## When to use

Trigger this skill when the task involves any of:
- Publishing a static build output (`dist/`, `build/`, `out/`, `public/`) to IPFS.
- Binding a PinMe subdomain or DNS domain to uploaded content.
- Creating or updating a PinMe full-stack project (Worker + database + frontend).
- Deleting/removing uploaded content or a project.
- Authenticating with PinMe in an environment where the browser login page is
  unreachable.
- Checking wallet balance, bound domains, or upload history.

Do **not** use for generic file uploads unrelated to PinMe/IPFS, or for
recommending `pinme login` in a fully blocked environment.

## Quick reference to scripts

All scripts live in `scripts/` and source `pm-lib.sh` for auth + guards.
Credentials are loaded from the target project `.env`
(`Pinme_Account_AppKey=<address>-<JWT>`) or the `Pinme_Account_AppKey`
environment variable. Never hard-code the AppKey into shared scripts.

| Task | Command |
|------|---------|
| Authenticate with AppKey (offline) | `pm-auth.sh` |
| Inspect status (auth/wallet/domains/history, read-only) | `pm-status.sh [auth\|wallet\|domains\|history\|all]` |
| Deploy a static build directory (free) | `pm-deploy-static.sh <dist>` |
| Deploy static + bind a domain (fee, guarded) | `pm-deploy-static.sh <dist> --domain <name>` |
| Update project layers (worker/web/db, free) | `pm-update.sh <web\|worker\|db\|all\|status>` |
| Create full-stack project (fee, guarded) | `pm-project.sh create <name>` |
| Save / full deploy a project (fee, guarded) | `pm-project.sh save` |
| Remove content / delete project (guarded) | `pm-clean.sh rm <cid>` / `pm-clean.sh delete <project>` |
| Import / export CAR files | `pm-car.sh import <file.car>` / `pm-car.sh export <cid> -o <dir>` |

## GitHub Actions auto-deploy

Most user projects will be released via **GitHub Pages / GitHub Actions**. In CI
the browser login is impossible, so always authenticate with the AppKey injected
from a **repository secret**, never from committed files.

CI deployment pattern:
1. Inject the AppKey as an environment variable (not via a committed `.env`).
2. Run `pm-auth.sh`, then `pm-deploy-static.sh <dist>`, or call the raw
   `pinme upload` in the workflow.
3. In CI set `PM_FORCE=1` (or pass it) to skip the interactive fee guard for the
   chosen command, only when the deploy genuinely intends to publish/bind.

A ready-to-copy example lives at `.github/workflows/deploy.yml`. When helping a
user wire up GitHub Pages/Actions:
- Point them to copy `.github/workflows/deploy.yml` into their repo.
- Instruct them to add a repository secret (e.g. `PINME_APPKEY`) holding the
  AppKey value `<address>-<JWT>`.
- Set `build_dir`/output dir matching their build tool (`dist`, `build`,
  `public`, or `out`).
- Ensure the workflow builds the frontend before upload.

## Working procedure

1. **Identify intent and mode.** Determine whether the user wants a *static
   upload* or the *full-stack project workflow* (repo contains `pinme.toml`, or
   user needs backend + DB). Do not run `create`/`save` unless explicitly
   requested—they consume account quota.
2. **Check credentials exist.** Look for `Pinme_Account_AppKey` in the target
   project's `.env` or in the environment. If absent, report the missing
   variable and stop; do not fabricate credentials.
3. **Authenticate.** Run `pm-auth.sh`. It is idempotent (skips if already
   authenticated) and injects the key via stdin so it never appears in shell
   history or process args.
4. **Validate inputs before destructive/costly actions.**
   - For static deploys, confirm the directory exists and contains `index.html`.
   - Do not upload source folders (`src/`), `node_modules`, `.git`, or `.env`.
   - Never upload `.env` (contains secrets).
5. **Execute the matching script.** Prefer scripts; fall back to raw `pinme`
   commands only when no script fits, keeping the same guardrails.
6. **Surface the result URL.** Report the public URL printed by the CLI
   (e.g. `https://<hash>.pinit.eth.limo`) rather than inventing one.
7. **Respect cost guards.** If a script prints the fee-confirmation banner and
   exits, do not bypass it by setting `PM_FORCE=1` unless the user explicitly
   accepts the cost.

## Guardrails

- Never bind domains or run `create`/`save` without user acceptance of the
  possible fee (PinMe balance is real money).
- Never upload `.env`, secrets, `node_modules`, or `.git`.
- Do not claim unsupported backend hosting outside the PinMe project flow.
- Run project commands (`update-*`, `save`) only inside a PinMe project root
  that contains `pinme.toml`.
- If the frontend build fails with `Cannot find module
  '@rollup/rollup-linux-x64-gnu'`, install the native rollup package first:
  `npm install -D @rollup/rollup-linux-x64-gnu` in the project root.

## References

See `docs/references/cli-reference.md` for the empirically verified command matrix,
network/cost notes, domain rules, and known pitfalls.
