---
description: Address the latest automated code review findings on a PR through stacked fix PRs
---

# Address code review findings

Fix the findings of the **latest** automated code review posted on the pull request for the current branch
(or on PR $ARGUMENTS, when given). The fixes land in stacked PRs on top of that PR, never on the PR branch
itself, so each set can be reviewed in isolation:

```
<PR branch>  ←  <PR branch>-auto-code-review-fix-trivial  ←  <PR branch>-auto-code-review-fix
   (#PR)              (trivial findings)                          (non-trivial findings)
```

The chain is linear on purpose: `gh stack` only models a single chain, so the non-trivial branch builds on
the trivial one rather than on the PR branch directly.

## Procedure

1. **Identify the PR and the review.**
   - `command gh pr view [$ARGUMENTS] --json number,url,headRefName,comments`. (`gh` is wrapped in shell sessions;
     always call `command gh`.)
     (Backend, Frontend, AI Assistant); address **all** of them, not only the last comment.
   - Also check inline review comments if the review posts them: `command gh api repos/{owner}/{repo}/pulls/<n>/comments`.
   - List the findings (file, line, severity, suggestion) before touching code.

2. **Derive the commit message pattern.** Look at the PR branch's own commits, excluding merges and commits pulled
   from `main`: `git log --no-merges --format='%h %an %s' origin/main..HEAD`. Reuse their tags and issue number
   and prefix them with `[auto-code-review-fix]`.
   One commit per logical fix or area; end each with the session's Co-Authored-By attribution.

3. **Classify each finding.**
   - **Trivial**: a local, mechanical change with no design decision, e.g. switching to an existing builder, a
     one-line dedupe, a rename, or a missing guard that mirrors a neighbour.
   - **Non-trivial**: new infrastructure (test DB, CI services), new props or APIs across components, behaviour
     changes, or anything needing a judgement call.
   - If a finding is wrong or does not apply, do not fix it; say why in the final report.

4. **Create the branches from the PR branch's pushed head** (never commit on the PR branch itself):

   ```sh
   git checkout -b <PR branch>-auto-code-review-fix-trivial <PR branch>
   # ... trivial fixes, commits ...
   git checkout -b <PR branch>-auto-code-review-fix
   # ... non-trivial fixes, commits ...
   ```

   Skip a branch if its bucket is empty; then the other one sits directly on the PR branch.

5. **Implement following the repo rules** (root and area `AGENTS.md`).

6. **Verify each branch before committing**, and record what you ran:
   - Backend / AI Assistant: the touched tests, then the area's full suite; `ruff check` and `ruff format --check`;
     mypy on new files.
   - Frontend: `eslint`, `prettier --check`, and `vue-tsc --noEmit` on the touched files.
   - For a new test guarding a security boundary, do a **mutation check**: break the guarded code on purpose and
     confirm the test fails, then restore it with `git checkout -- <file>` (never `cp`: it may prompt and silently
     not restore).
   - Say what was _not_ verified (e.g. no browser check).

7. **Stop and ask for confirmation** before pushing or opening PRs. Summarise per branch: commits, the findings
   each one fixes, verification, and any skipped findings.

8. **Push.** SSH may not work in sessions (no key). Push over HTTPS with the gh credential helper:

   ```sh
   GH=$(whence -p gh)
   git -c credential.helper= -c "credential.helper=!$GH auth git-credential" \
     push -u https://github.com/<owner>/<repo>.git <branch>
   ```
   - If the branch touches `.github/workflows/*`, the push is rejected without the `workflow` token scope. Ask the
     user to run `! command gh auth refresh -h github.com -s workflow`, then retry.
   - To rewrite an already-pushed fix branch, use `--force-with-lease=<branch>:<old sha>`; never force-push the PR
     branch or `main`.
   - Verify with `command gh api repos/<owner>/<repo>/branches/<branch> --jq .commit.sha`.

9. **Open the PRs**, each based on the branch below it in the chain:

   ```sh
   command gh pr create --base <PR branch> --head <PR branch>-auto-code-review-fix-trivial --assignee @me \
     --title "[auto-code-review-fix][<tags>][#<issue>] <summary>" --body-file <file>
   command gh pr create --base <PR branch>-auto-code-review-fix-trivial --head <PR branch>-auto-code-review-fix ...
   ```
   - GitHub does not allow requesting a review from the PR author, so assign the user (`--assignee @me`) instead.
   - Body: "Stacked on #<base PR>", which findings each change addresses (severity + rule cited by the review),
     verification, and what was not verified. End with the session's PR attribution line.
   - Write body files under `$CLAUDE_JOB_DIR/tmp` (or another scratch dir), not in the repo.

10. **Add the PRs to `gh stack`.**
    - `command gh stack view`: if the PR branch belongs to a stack, note its number `N`.
    - Append the new PRs on top: `command gh stack link N <trivial PR> <non-trivial PR>`. If there is no stack yet:
      `command gh stack link <base PR> <trivial PR> <non-trivial PR>`.
    - `gh stack link` only changes GitHub. If local tracking is now stale (`gh stack checkout N` reports "local
      stack composition differs from remote"), back up `$(git rev-parse --git-common-dir)/gh-stack` and run
      `command gh stack unstack --local` then `command gh stack checkout N`. `--local` never touches GitHub.
    - `checkout` switches branches: switch back to the PR branch afterwards and confirm every branch's local head
      matches the remote.

11. **Final report**: the PR links with their base chain, commits per branch, findings fixed versus skipped (and
    why), verification results, the merge order (bottom PR first, or `gh stack merge`), and anything still needing
    the user (e.g. watching a new CI job's first run).
