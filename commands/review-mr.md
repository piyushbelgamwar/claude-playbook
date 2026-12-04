---
description: Review a merge request or the current diff against team CLAUDE.md standards
argument-hint: "[optional MR id, branch, or focus]"
context: fork
agent: code-reviewer
background: false
---

Review the current changes against the team standards in CLAUDE.md and the rules/*.md files that match the changed files (read them; they only auto-load when a matching file is read).

Focus (optional): $ARGUMENTS

If an MR id, branch, or topic is given, review that scope. Otherwise review the current branch versus the module's default branch (`git diff` and `git log`).

This runs in an isolated `code-reviewer` subagent with a fresh context, so it has not seen the conversation and does not inherit your assumptions. It is read-only: its tools are Read, Glob, Grep and Bash, and the readonly-reviewer hook limits Bash to plain `git status/diff/log/show`. Produce a review only.

Check for:

- Compliance with CLAUDE.md and rules/*.md, including Angular, Java 17 / Spring Boot, REST, MySQL, AWS, testing, and git conventions that apply to this diff
- Security issues: secrets, hardcoded credentials, auth gaps, SQL injection, overly broad IAM, public S3, DynamoDB scans, PII in logs
- Missing or weak tests for behaviour that changed
- API contract changes that were not updated alongside the code
- Unnecessary scope, unexplained dependency additions, or style that fights the module

Output format:

1. Summary (2–5 sentences)
2. Blocking issues, if any, each with file, why it violates a standard, and a concrete fix
3. Non-blocking suggestions
4. What looks good
5. Testing gaps

If the diff is empty, say so and stop.
