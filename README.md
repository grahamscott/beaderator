# Beaderator

Autonomous epic execution for beads. Implements issues serially with fresh Claude sessions, then reviews and commits.

```mermaid
flowchart TD
    A[Start] --> B{Ready issues?}
    B -->|Yes| C[Pick next issue]
    C --> D[Spawn Claude session]
    D --> E[Implement with TDD]
    E --> F{Success?}
    F -->|Yes| G[bd close issue]
    F -->|No| H[bd comments BLOCKED]
    G --> B
    H --> B
    B -->|No| I[Review phase]
    I --> J[Spawn Claude session]
    J --> K{All criteria met?}
    K -->|Yes| L[git commit]
    L --> M[bd close epic]
    M --> N[Done]
    K -->|No| O[Create/unblock issues]
    O --> P{Max cycles?}
    P -->|No| B
    P -->|Yes| Q[Manual review needed]
```

## Dependencies

- [beads](https://github.com/steveyegge/beads) - AI-native issue tracking
- [superpowers](https://github.com/obra/superpowers) - Claude Code skills (recommended for TDD skill)

## Usage

```bash
~/beaderator/beaderator.sh <epic-id>
```

## Epic Requirements

- Epic must have children: `bd create --parent=<epic> ...`
- Children must block epic: `bd dep add <epic> <child>`
- Validate with: `bd swarm validate <epic>`

## What it does

1. Picks next ready issue from epic
2. Spawns Claude to implement using TDD
3. Repeats until no ready issues
4. Reviews all work, either commits or creates new issues
5. Loops up to 3 cycles

## Logs

Output goes to `~/beaderator/logs/`. Check there if something fails.

## Config

| Variable | Default | Description |
|----------|---------|-------------|
| `CLAUDE_CMD` | `claude --dangerously-skip-permissions` | Claude invocation |
| `LOG_DIR` | `~/beaderator/logs` | Log location |
| `MAX_REVIEW_CYCLES` | `3` | Max outer loops |
