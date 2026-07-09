# AI Review Platform MVP Implementation Roadmap

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deliver the approved local GitHub-to-Jira AI review workflow as seven independently testable implementation increments.

**Architecture:** Build one Elixir/Phoenix application in `apps/core` and one React/TypeScript application in `apps/web`, then package the React build inside one OTP release. SQLite remains the durable source of truth; external CLIs and ACP agents are isolated behind typed adapters.

**Tech Stack:** Elixir, Phoenix, Ecto SQLite, React, strict TypeScript, Vite, pnpm, OpenAPI, server-sent events, ACP over JSON-RPC/stdio, ExUnit, Vitest, Testing Library, Playwright.

## Documentation and Artifact Disposition

- **Temporary artifacts:** none; this roadmap and its seven plans are execution records.
- **Promote if validated:** architectural decisions that remain operationally important into `docs/adr/`.
- **Delete if not durable:** generated test data and local workspaces only; keep approved specs and plans.

---

## Why This Is a Plan Set

The approved specification contains seven substantial subsystems with different failure modes and test boundaries. A single task list would be too large to review and too risky to execute atomically. Each plan below ends in working, demonstrable software and a clean commit history.

Execute the plans in order. A later plan may depend on committed APIs from earlier plans, but it MUST NOT rewrite earlier domain boundaries to bypass them.

## Plan Sequence

1. [`2026-07-09-foundation-local-shell.md`](./2026-07-09-foundation-local-shell.md)
   Creates the polyglot repository, Phoenix/SQLite runtime, React shell, localhost bootstrap session, static asset integration, and root verification commands.

2. [`2026-07-09-repository-policy-configuration.md`](./2026-07-09-repository-policy-configuration.md)
   Adds repositories, groups, memberships, schedules, versioned YAML/UI policy sources, deterministic policy resolution, configuration APIs, and configuration screens.

3. [`2026-07-09-cli-connectors-event-discovery.md`](./2026-07-09-cli-connectors-event-discovery.md)
   Adds the safe subprocess runner, capability checks, `gh` and `acli` read adapters, immutable normalized events, manual/scheduled discovery, Jira-key ranking, and review opportunities.

4. [`2026-07-09-durable-review-pipeline.md`](./2026-07-09-durable-review-pipeline.md)
   Adds content-addressed artifacts, durable runs/stages/leases, context manifests, ephemeral workspaces, deterministic risk classification, retry/dead-letter behavior, and restart recovery.

5. [`2026-07-09-acp-analysis-runtime.md`](./2026-07-09-acp-analysis-runtime.md)
   Adds ACP transport and sessions, Cursor and Pi profiles, enforced sandbox launchers, five structured analyzers, validation/repair, bounded fan-out, finding normalization, synthesis, and internal proposal creation.

6. [`2026-07-09-approval-effects-follow-up.md`](./2026-07-09-approval-effects-follow-up.md)
   Adds proposal revisions, partial approval, final review-state confirmation, emergency stop, stale-head checks, idempotent formal GitHub review effects, uncertain-effect reconciliation, audit history, SSE updates, and follow-up detection.

7. [`2026-07-09-release-hardening-e2e.md`](./2026-07-09-release-hardening-e2e.md)
   Adds retention cleanup, complete redaction and security checks, fake executable fixtures, scan-to-effect Playwright coverage, self-contained OTP packaging, macOS/Linux sandbox smoke tests, and release CI.

## Shared File and Module Contracts

The following names are fixed across all plans.

### Repository Roots

- Elixir application: `apps/core`
- React application: `apps/web`
- Versioned policy files: `config/policies`
- Generated React API types: `apps/web/src/api/generated.ts`
- Elixir tests: `apps/core/test`
- React tests: colocated as `*.test.ts` or `*.test.tsx`
- Browser tests: `apps/web/e2e`
- Runtime data: platform data directory resolved by `Maestro.RuntimePaths`

### Elixir Domains

- `Maestro.RuntimePaths`
- `Maestro.Installation`
- `Maestro.Capabilities`
- `Maestro.Repositories`
- `Maestro.Policies`
- `Maestro.Connectors`
- `Maestro.Events`
- `Maestro.Discovery`
- `Maestro.Artifacts`
- `Maestro.Context`
- `Maestro.Workspaces`
- `Maestro.Pipelines`
- `Maestro.AI`
- `Maestro.Analysis`
- `Maestro.Reviews`
- `Maestro.Effects`
- `Maestro.FollowUp`
- `Maestro.Audit`

Provider-specific code lives below adapter namespaces such as:

- `Maestro.Connectors.GitHub`
- `Maestro.Connectors.Jira`
- `Maestro.AI.ACP`
- `Maestro.Sandbox.Darwin`
- `Maestro.Sandbox.Linux`

No provider payload type may cross into a domain API.

`Maestro.Capabilities` composes connector health from
`Maestro.Connectors.Capability`, agent health from
`Maestro.Capabilities.AgentHealth`, and sandbox health from
`Maestro.Sandbox.Health`. `/api/v1/capabilities` has one OpenApiSpex operation
and one response schema containing `connectors`, `agents`, and `sandboxes`;
later plans extend that schema rather than introducing parallel capability
contexts or endpoints.

### API Contract

All JSON endpoints use `/api/v1`.

The stable route groups are:

- `/api/v1/health`
- `/api/v1/session/bootstrap`
- `/api/v1/capabilities`
- `/api/v1/repositories`
- `/api/v1/groups`
- `/api/v1/schedules`
- `/api/v1/policies`
- `/api/v1/opportunities`
- `/api/v1/runs`
- `/api/v1/proposals`
- `/api/v1/decisions`
- `/api/v1/effects`
- `/api/v1/audit`
- `/api/v1/settings/emergency-stop`
- `/api/v1/events/stream`

OpenAPI is the source for generated frontend request and response types. Handwritten TypeScript request or response shapes are prohibited after generation is introduced.

### Identifier and Time Rules

- Persisted IDs use `Ecto.UUID`.
- External IDs remain strings.
- Timestamps are UTC `:utc_datetime_usec`.
- Correlation IDs are UUIDs.
- Content identity uses lowercase SHA-256 hex.
- API enum values use snake case and map exactly to persisted enum values.

### Pipeline States

Run states are:

```text
discovered
queued
running
awaiting_approval
approved
rejected
applying
applied
stale
failed
dead_letter
cancelled
```

Stage states are:

```text
pending
ready
leased
completed
retry_wait
failed
dead_letter
cancelled
```

Effect states are:

```text
proposed
validated
authorized
applying
applied
uncertain
failed
reconciled
```

Elixir pattern matching and TypeScript switches over these values MUST include exhaustive handling.

### Testing Commands

Plans converge on these root commands:

```bash
just format-check
just lint
just typecheck
just test
just test-e2e
just build
```

Tests MUST inject connector, clock, UUID, filesystem, sandbox, and ACP boundaries. Tests MUST NOT invoke a real GitHub, Jira, or model account.

### Commit Boundaries

Each numbered task in a phase ends with one focused commit. Use conventional commit subjects:

- `build:` repository and toolchain changes;
- `feat:` user-visible or domain capability;
- `test:` test-only infrastructure or coverage;
- `docs:` architecture or operating documentation;
- `fix:` defects found while executing the plans.

## Acceptance-Criteria Coverage

The approved design acceptance criteria are covered as follows:

1. Self-contained runtime without Elixir or Node: Plan 7.
2. `gh`, `acli`, and ACP capability detection: Plans 3 and 5.
3. Repository, group, schedule, and policy configuration: Plan 2.
4. Deduplicated manual and scheduled discovery: Plan 3.
5. Immutable run policy, context, workspace, and correlation records: Plans 2 and 4.
6. Five sandboxed ACP analyzers: Plan 5.
7. Required and advisory analyzer behavior: Plan 5.
8. Jira degradation warning: Plans 3 and 4.
9. Proposal edit, partial approval, rejection, and regeneration: Plan 6.
10. Explicit final GitHub review state: Plan 6.
11. Changed-head invalidation: Plan 6.
12. Exactly one formal GitHub review: Plan 6.
13. Emergency stop: Plan 6.
14. Restart recovery: Plan 4.
15. Run, AI, policy, decision, effect, and audit inspection: Plans 2, 4, 5, and 6.
16. Unit, contract, integration, E2E, sandbox, and release tests: Plans 1 through 7, finalized in Plan 7.

## Execution Rule

Do not begin a later plan until the current plan's final verification command passes and its working tree is clean. If a required external tool is unavailable during implementation, use the plan's fake executable fixture; do not weaken the adapter contract or skip the test boundary.
