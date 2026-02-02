# Beaderator Design

Autonomous epic execution loop for beads-managed work.

## Overview

Beaderator is a shell-based orchestrator that processes a beads epic serially, spawning fresh Claude sessions per issue to maintain clean context. It implements a nested loop: an inner loop implements all ready issues, then a review phase either commits the work or creates new issues for another cycle.

## Goals

1. **Unattended batch execution** - Run overnight, wake up to completed work or bug reports
2. **Human review at commit time** - Autonomous work with human checkpoint before final commit
3. **Context management** - Fresh Claude session per issue prevents context exhaustion

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     Beaderator Loop                              │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  OUTER LOOP (max 3 cycles, until review passes clean)           │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │                                                            │ │
│  │  INNER LOOP (serial implementation)                        │ │
│  │    1. bd ready --parent=<epic> --limit=1 → next issue      │ │
│  │    2. Spawn fresh claude process                           │ │
│  │    3. Claude implements using TDD skill                    │ │
│  │    4. On success: bd close <issue>                         │ │
│  │       On failure: bd comments add <issue> "BLOCKED: ..."   │ │
│  │    5. Repeat until no ready issues                         │ │
│  │                                                            │ │
│  └────────────────────────────────────────────────────────────┘ │
│                          ↓                                      │
│  REVIEW PHASE (fresh context)                                   │
│    1. Analyze blocked issues, create prerequisite work          │
│    2. Review all changes against epic acceptance criteria       │
│    3. If clean: git commit + bd close <epic> → EXIT             │
│    4. If new work created: → OUTER LOOP                         │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

## Prerequisites

### Epic Structure

Beaderator requires idiomatically structured epics:

1. **Parent-child relationship**: Children created with `bd create --parent=<epic>`
2. **Dependency direction**: Epic depends on children (`bd dep add <epic> <child>`)

This enables:
- `bd ready --parent=<epic>` to find ready children
- `bd swarm validate <epic>` to verify structure
- `bd children <epic>` to list all children

### Validation

Before starting, beaderator validates the epic:
```bash
bd swarm validate <epic-id>
# Must show "Swarmable: YES"
```

## Components

### beaderator.sh

Main orchestrator script. Handles:
- Epic validation
- Inner loop (issue implementation)
- Outer loop (review cycles)
- Exit conditions (success, max cycles, errors)

### prompts/implement.md

Prompt template for implementing a single issue. Instructs Claude to:
- Read issue details via `bd show`
- Use TDD skill for implementation
- Close issue on success or add BLOCKED comment on failure
- Not commit or work on other issues

### prompts/review.md

Prompt template for review phase. Instructs Claude to:
- Analyze any BLOCKED issues and create prerequisite work
- Review all changes against epic acceptance criteria
- Run tests
- Either commit and close epic, or leave open for next cycle

## Prompt Templates

### Implementation Prompt

```markdown
You are implementing a single issue from a beads epic.

Epic: {{EPIC_ID}}
Issue: {{ISSUE_ID}}
Working directory: {{WORKDIR}}

## Setup

Run these commands to understand the work:
- `bd show {{ISSUE_ID}}` - Full issue details and acceptance criteria
- `bd show {{EPIC_ID}}` - Overall epic context

## Implementation

Use the TDD skill to implement this issue:
1. Write failing tests first
2. Implement until tests pass
3. Refactor if needed

## Completion

When finished:
- If successful: `bd close {{ISSUE_ID}}`
- If blocked (missing dependency, unclear requirement, etc.):
  `bd comments add {{ISSUE_ID}} "BLOCKED: <specific reason>"`

## Constraints

- Do NOT commit changes
- Do NOT work on other issues
- Do NOT modify the epic itself
```

### Review Prompt

```markdown
You are reviewing an epic after an implementation cycle.

Epic: {{EPIC_ID}}
Working directory: {{WORKDIR}}

## Phase 1: Analyze Blocked Issues

Check for issues with BLOCKED comments:
```bash
bd children {{EPIC_ID}} | while read line; do
  id=$(echo "$line" | awk '{print $2}')
  bd comments "$id" 2>/dev/null | grep -q "BLOCKED:" && echo "$id"
done
```

For each blocked issue:
1. Read the BLOCKED comment to understand why
2. Create prerequisite issues: `bd create --parent={{EPIC_ID}} --title="..." --type=task`
3. Add dependency: `bd dep add {{EPIC_ID}} <new-issue>` then `bd dep add <blocked-issue> <new-issue>`
4. Reopen blocked issue: `bd reopen <blocked-issue>`

## Phase 2: Review Completed Work

1. Check changes: `git diff main`
2. Run tests: (project-specific test command)
3. Verify epic acceptance criteria in `bd show {{EPIC_ID}}`

## Decision

If MORE WORK NEEDED (unblocked issues, new bugs found):
- Create issues under epic as needed
- Do NOT close the epic
- Exit - next cycle will process new work

If ALL COMPLETE AND APPROVED:
- Commit: `git add -A && git commit -m "feat: <epic summary>

Implements {{EPIC_ID}}

Co-Authored-By: Claude <noreply@anthropic.com>"`
- Close epic: `bd close {{EPIC_ID}}`
```

## Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `CLAUDE_CMD` | `devx claude` | Command to invoke Claude CLI |
| `MAX_REVIEW_CYCLES` | `3` | Maximum outer loop iterations |

## Usage

```bash
# Basic usage
~/beaderator/beaderator.sh <epic-id>

# Example
~/beaderator/beaderator.sh theme-analyzer-3t9
```

## Exit Conditions

| Condition | Exit Code | Meaning |
|-----------|-----------|---------|
| Epic closed | 0 | Success - work committed |
| Max cycles reached | 1 | Manual review needed |
| Invalid epic | 2 | Epic not swarmable |
| No issues found | 3 | Epic has no children |

## Logging

Beaderator logs progress to stdout:
```
=== Beaderator: theme-analyzer-3t9 ===
--- Cycle 1 of 3 ---
Implementing: theme-analyzer-gm1
Completed: theme-analyzer-gm1
Implementing: theme-analyzer-fb2
Completed: theme-analyzer-fb2
--- Review Phase ---
Review created new work, continuing...
--- Cycle 2 of 3 ---
...
=== Epic completed and closed ===
```

## Beads Integration

Beaderator uses these beads primitives:

| Command | Purpose |
|---------|---------|
| `bd swarm validate` | Pre-flight epic validation |
| `bd ready --parent` | Find next ready issue |
| `bd show` | Read issue/epic details |
| `bd close` | Mark issue/epic complete |
| `bd comments add` | Log blocked status |
| `bd create --parent` | Create child issues |
| `bd dep add` | Add dependencies |
| `bd reopen` | Reopen blocked issues |

## Future Enhancements

1. **Parallel mode** - Use `bd swarm` for parallel issue execution
2. **Gate integration** - Use `bd gate` for human checkpoints mid-epic
3. **Formula conversion** - Package as reusable beads formula
4. **Progress notifications** - Slack/email on cycle completion
