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
