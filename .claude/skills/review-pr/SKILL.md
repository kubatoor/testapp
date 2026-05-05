---
description: Reviews the current PR or branch changes against main.
  Use when asked to "review", "check my changes", or before merging.
disable-model-invocation: true
allowed-tools: Read Grep Glob Bash
context: fork
agent: reviewer
---

Review the current changes:

1. Run `git diff main --stat` for an overview
2. Run `git diff main` for the full diff
3. Analyze each changed file for issues
4. Check that tests exist for new functionality
5. Look for security vulnerabilities
6. Verify error handling

Organize findings by severity (Critical / Warning / Suggestion).
