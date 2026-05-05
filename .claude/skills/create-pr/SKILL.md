---
description: Creates a well-structured GitHub PR with description
disable-model-invocation: true
allowed-tools: Bash Read Grep
---

Create a PR for the current branch:

1. Run `git diff main --stat` to summarize changes
2. Run `git log main..HEAD --oneline` for commit history
3. Generate a title using conventional commits format
4. Write a PR body with these sections:
   - **Summary**: What changed and why (2-3 sentences)
   - **Changes**: Bullet list of specific changes
   - **Testing**: How this was tested
   - **Notes**: Anything reviewers should know
5. Run: `gh pr create --title "..." --body "..."`
