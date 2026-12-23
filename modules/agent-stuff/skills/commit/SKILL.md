---
name: commit
description: "Read this skill before making git commits"
---

Create a git commit for the current changes, with a subject in the format of the project it belongs to.

## Format

### XWiki projects

For repositories under the `xwiki`, `xwiki-contrib` or `xwikisas` GitHub organizations, including forks of them:

`<ISSUE-ID>: <issue title>`, for example `GUIDEDTOUR-38: Add a Getting Started default tour`

- Use the issue's title verbatim, and describe what the commit does in the body. For a security fix, use a neutral description instead of the title, so the commit doesn't reveal the vulnerability.
- For a trivial change without an issue, use `[Misc] <summary>`.

### Personal projects

For everything else:

`<type>(<scope>): <summary>`

- `type` REQUIRED. Use `feat` for new features, `fix` for bug fixes. Other common types: `docs`, `refactor`, `chore`, `test`, `perf`.
- `scope` OPTIONAL. Short noun in parentheses for the affected area (e.g., `api`, `parser`, `ui`).
- `summary` REQUIRED. Short, imperative, <= 72 chars, no trailing period.

## Notes

- Body is OPTIONAL. If needed, add a blank line after the subject and write short paragraphs.
- Do NOT include breaking-change markers or footers.
- Do NOT add sign-offs (no `Signed-off-by`).
- Only commit; do NOT push, unless the user asks for it.
- When pushing to GitHub over HTTPS, use the `gh` login instead of the `store` credential helper, which has no GitHub credentials: `git -c credential.helper= -c 'credential.helper=!gh auth git-credential' push <remote> <ref>`. It pushes as the active `gh` account (`gh auth status`), so switch with `gh auth switch` first if the remote belongs to the other account. Don't change the git config for it.
- If it is unclear whether a file should be included, ask the user which files to commit.
- Treat any caller-provided arguments as additional commit guidance. Common patterns:
  - Freeform instructions should influence scope, summary, and body.
  - File paths or globs should limit which files to commit. If files are specified, only stage/commit those unless the user explicitly asks otherwise.
  - If arguments combine files and instructions, honor both.

## Steps

1. Infer from the prompt if the user provided specific file paths/globs and/or additional instructions.
2. Review `git status` and `git diff` to understand the current changes (limit to argument-specified files if provided).
3. Run `git remote -v` to pick the format. (Optional) Run `git log -n 50 --pretty=format:%s` to see commonly used scopes.
4. If there are ambiguous extra files, ask the user for clarification before committing.
5. Stage only the intended files (all changes if no files specified).
6. Run `git commit -m "<subject>"` (and `-m "<body>"` if needed).
