You are reviewing an epic after an implementation cycle.

Epic: {{EPIC_ID}}
Working directory: {{WORKDIR}}

## Phase 1: Analyze Blocked Issues

Check for issues with BLOCKED comments:
```bash
for id in $(bd children {{EPIC_ID}} -q 2>/dev/null | awk '{print $1}'); do
  if bd comments "$id" 2>/dev/null | grep -q "BLOCKED:"; then
    echo "Blocked: $id"
    bd comments "$id" 2>/dev/null | grep "BLOCKED:"
  fi
done
```

For each blocked issue:
1. Read the BLOCKED comment to understand why
2. Create prerequisite issues: `bd create --parent={{EPIC_ID}} --title="..." --type=task`
3. Add dependencies:
   - `bd dep add {{EPIC_ID}} <new-issue>` (epic depends on new issue)
   - `bd dep add <blocked-issue> <new-issue>` (blocked issue depends on new issue)
4. Reopen blocked issue: `bd reopen <blocked-issue>`

## Phase 2: Review Completed Work

1. Check what changed: `git diff main`
2. Run tests (use project-appropriate command)
3. Review epic acceptance criteria: `bd show {{EPIC_ID}}`
4. Check for regressions or missed edge cases

## Decision

**If MORE WORK NEEDED** (unblocked issues, new bugs found, blocked issues with new prereqs):
- Create any additional issues under epic as needed
- Do NOT close the epic
- Exit normally - next cycle will process new work

**If ALL COMPLETE AND APPROVED**:
1. Stage changes: `git add <specific-files>` (avoid secrets, binaries)
2. Commit with message:
```bash
git commit -m "$(cat <<'EOF'
feat: <brief epic summary>

Implements {{EPIC_ID}}

Co-Authored-By: Claude <noreply@anthropic.com>
EOF
)"
```
3. Close epic: `bd close {{EPIC_ID}} --reason="All issues implemented and reviewed"`
