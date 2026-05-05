---
description: Systematic debugging workflow. Use when something is broken,
  tests fail, or there's an error to investigate.
allowed-tools: Read Edit Bash Grep Glob
---

Debug $ARGUMENTS systematically:

1. **Reproduce**: Run the failing command/test to see the exact error
2. **Locate**: Use stack traces and grep to find the source
3. **Understand**: Read the surrounding code and recent git changes
4. **Hypothesize**: Form a theory about the root cause
5. **Fix**: Implement the minimal fix
6. **Verify**: Run the original failing command — it should pass
7. **Regression**: Check for similar issues elsewhere
8. **Test**: Add a test that would catch this in the future
