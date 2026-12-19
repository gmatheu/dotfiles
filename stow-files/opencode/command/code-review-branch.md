# Agent Command: Code Review — Branch vs origin/main

## Task

Perform a comprehensive code review of all changes in the current branch compared to `origin/main` or, in case of a stacked branch, the parent branch.

## Scope

Review the following project areas separately:

1. `projects/app/python/` — Backend (Python/FastAPI)
2. `projects/app/frontend/` — Frontend (Vue/TypeScript/Nuxt)
3. `projects/pdf-generation-service/` — PDF Service (TypeScript/Node/Playwright)

## Instructions

### Scope Boundary

**Only review code changes introduced by this branch.** (Take into account that this branch can be stacked into another branch, in which case only need to review the changes introduced by this branch).
Do NOT review pre-existing code that the branch merely touches or calls into.
If you encounter a pre-existing issue that is **major or critical**, alert it as a side note (e.g., "⚠️ Pre-existing: ...") but do NOT let it block approval of the branch changes.

### Prior Review Awareness

Before reviewing, check for previous review rounds to avoid re-raising addressed points:

- **GitHub PR comments/reviews**: `gh pr view <pr-number> --comments` or `gh api repos/{owner}/{repo}/pulls/{number}/reviews`
- **tuicr review comments** (if present in the repo): check the active review session for existing comments

### Review Steps

For each project area:

1. Read the full diff: `git diff origin/main -- <project-path>`
2. Review every changed/added file

## Evaluation Criteria

- **Security** — injection, traversal, SSRF, XSS, credential leaks, DoS vectors
- **Correctness** — logic bugs, race conditions, error handling, edge cases
- **Maintainability** — code clarity, duplication, naming, test coverage, type safety
- **Patterns** — follow existing conventions; do NOT force patterns that aren't idiomatic to the codebase

## Output Format

For each finding, provide:

- **Severity**: CRITICAL | HIGH | MEDIUM | LOW
- **Probability**: High | Medium | Low (likelihood of occurrence in production)
- **File & Line**: exact location
- **Code snippet**: the problematic code
- **Issue**: concise description
- **Fix**: concrete recommendation

Additionaly, if tuicr is available, create a local session with the same comments.

## Follow-up actions

- If PR for this branch, let's ask whether these comments need to be posted on the PR (inline in the file number where it was found, use `tuicr` to inline comments if present.

## Additional Requirements

- Classify criticality considering probability of occurrence (a rare edge-case crash is lower priority than a common data-loss bug)
- Suggest refactor opportunities worth pursuing in the future
- Be concrete: cite exact files, line numbers, and code snippets
- Do not fabricate findings — ground every claim in the actual diff
