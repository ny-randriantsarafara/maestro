# AI-Orchestrated Engineering Review Platform MVP Design

**Status:** Approved design  
**Date:** 2026-07-09  
**Target:** Local personal deployment on macOS and Linux  
**Core:** Elixir/Phoenix  
**Frontend:** React with strict TypeScript  

## 1. Purpose

This document defines the first implementation slice of the AI-orchestrated engineering review platform. It specializes the platform-level requirements into a buildable MVP without weakening the original safety, policy, audit, or extensibility guarantees.

The MVP follows one complete workflow:

1. discover a GitHub pull request through `gh`;
2. resolve Jira context through `acli`;
3. create an isolated local review workspace;
4. run specialized review analyzers through an ACP-compatible coding agent;
5. synthesize and validate a review proposal;
6. present the proposal in a local React interface;
7. require a human to edit, partially approve, reject, or approve it;
8. submit exactly one approved formal GitHub review;
9. retain the event, policy, AI, decision, effect, and follow-up history.

The product is a local engineering control plane, not a hosted service and not an autonomous coding agent.

## 2. Validated Product Decisions

The approved design uses these constraints:

- The first release is for one local user.
- The UI is reachable only from the machine running Maestro.
- GitHub access uses an authenticated `gh` CLI.
- Jira access uses an authenticated `acli` CLI.
- Pull requests are discovered by manual scan and configurable scheduled polling.
- Every review run uses an ephemeral checkout at the pull request head revision.
- AI coding agents are integrated through Agent Client Protocol (ACP).
- Cursor Agent is supported through its native ACP mode.
- Pi is supported through the community `pi-acp` bridge.
- Review analysis uses separate correctness, security, tests, maintainability, and architecture passes, followed by synthesis.
- Correctness, security, and tests are required analyzers by default.
- Maintainability and architecture are advisory analyzers by default.
- Missing Jira context does not stop a review; it produces a prominent incomplete-context warning.
- Review effects are formal GitHub reviews containing a summary and selected inline comments.
- The AI may recommend `COMMENT`, `APPROVE`, or `REQUEST_CHANGES`, but the human chooses and confirms the final state.
- The application uses embedded SQLite persistence.
- Repositories, groups, schedules, and common policy settings are editable in the UI.
- Advanced and version-controlled policy defaults are loaded from YAML.
- The application ships as self-contained macOS and Linux OTP releases with prebuilt React assets.
- End users do not need Elixir or Node at runtime.
- `gh`, `acli`, and at least one configured ACP agent remain external authenticated prerequisites.

## 3. Scope

### 3.1 Included

The MVP includes:

- local onboarding and external-tool capability checks;
- repository and repository-group configuration;
- manual and scheduled GitHub pull request discovery;
- immutable normalized events;
- deterministic hierarchical policy resolution;
- pull request and Jira context assembly;
- ephemeral read-only review workspaces;
- a durable and resumable review pipeline;
- five specialized analyzers and one synthesis pass;
- structured finding and proposal validation;
- proposal editing and partial approval;
- explicit final GitHub review-state selection;
- approved formal review submission;
- stale-head and duplicate-effect prevention;
- run history, failure visibility, audit history, and emergency stop;
- basic detection of new commits, replies, and CI changes during later scans.

### 3.2 Deferred

The MVP excludes:

- webhooks;
- cloud hosting;
- remote UI access;
- multiple users or tenants;
- Slack or Discord approval;
- PostgreSQL;
- runtime-downloaded plugins;
- autonomous review posting;
- autonomous code generation;
- autonomous ticket mutation;
- autonomous pull request creation or merge;
- independent frontend deployment;
- organization-wide analytics;
- learning from approval or rejection feedback.

These are deferred capabilities, not hidden extension requirements for the first implementation.

## 4. Architecture

### 4.1 Architectural Style

Maestro is a polyglot modular monolith.

The repository contains separate Elixir and React source projects, but the production result is one Elixir OTP release. The React application is compiled during the release build and served by Phoenix from `priv/static`.

The Elixir application contains explicit domain modules. It is not an Elixir umbrella. Runtime responsibilities remain in one supervision tree and one release until independent deployment is justified by operational evidence.

The React application communicates through a local HTTP API and a one-way live-update stream. It does not invoke external CLIs or access SQLite directly.

### 4.2 Repository Structure

```text
/
├── apps/
│   ├── core/
│   │   ├── config/
│   │   ├── lib/
│   │   │   ├── maestro/
│   │   │   └── maestro_web/
│   │   ├── priv/
│   │   │   ├── repo/migrations/
│   │   │   └── static/
│   │   ├── test/
│   │   └── mix.exs
│   └── web/
│       ├── src/
│       ├── test/
│       ├── package.json
│       ├── tsconfig.json
│       └── vite.config.ts
├── config/
│   └── policies/
│       └── default.yaml
├── docs/
│   ├── adr/
│   └── superpowers/specs/
├── justfile
├── mise.toml
├── pnpm-lock.yaml
└── pnpm-workspace.yaml
```

`just` provides a thin cross-language task layer. `mise` pins development tool versions. `pnpm` manages the React workspace. Nx and Turborepo are intentionally omitted because the repository has one JavaScript application and they do not own the Elixir build graph.

### 4.3 Production Topology

One Maestro process supervises:

- the Phoenix endpoint;
- the SQLite repository;
- the event router;
- the scheduled scan coordinator;
- durable stage dispatchers;
- bounded analyzer workers;
- the follow-up scanner;
- Phoenix PubSub for local notifications;
- process supervisors for connector and ACP subprocesses.

SQLite records are the source of truth. PubSub is used only to notify local subscribers about persisted state changes. Losing a PubSub message cannot lose work.

## 5. Core Domain Boundaries

### 5.1 Repositories

The Repositories domain owns:

- repository records;
- repository groups;
- deterministic group priority;
- scan schedules;
- connector configuration references;
- external subject identity mapping.

A repository may belong to multiple groups. Every policy-bearing group MUST have a unique integer priority for that repository. Lower priorities are applied first and higher priorities are applied later. Equal priorities are rejected during configuration validation.

### 5.2 Connectors

Connectors translate external systems into domain reads, normalized events, and effects.

The MVP defines these ports:

- `SourceControlReader`
  - list open pull requests;
  - fetch pull request metadata;
  - fetch changed files and diff;
  - fetch reviews, comments, and CI state;
  - resolve the current head revision.
- `WorkItemReader`
  - fetch a work item by key.
- `SourceControlEffect`
  - submit one formal review.

The first adapters are:

- `GhSourceControlConnector`;
- `AcliWorkItemConnector`;
- `GhReviewEffectConnector`.

External programs MUST be started with an argument vector through an Elixir port or equivalent process API. Commands MUST NOT be assembled into shell strings. Each invocation has:

- a declared capability;
- a sanitized environment;
- a working directory;
- a timeout;
- stdout and stderr limits;
- a recorded executable version;
- a normalized error result.

Connectors MUST use machine-readable output. The implementation MUST NOT scrape human-oriented terminal formatting. An unsupported CLI version fails capability validation before a run starts.

### 5.3 Events

The Events domain owns normalized, immutable facts.

Every event contains:

- ID;
- schema version;
- event type;
- source system, organization, workspace, and acquisition mode;
- occurred and received timestamps;
- actor, when known;
- subject type and external identifier;
- correlation ID, when present;
- normalized payload;
- source-event or computed idempotency key.

Polling produces semantic events by comparing the latest external snapshot with the persisted subject state:

- first observation emits `pull_request.opened`;
- a changed head revision emits `pull_request.synchronize`;
- a manual request emits `review.requested`;
- later comment, CI, close, and merge changes emit their corresponding normalized events.

Source payloads remain at the connector boundary. Event payloads use Maestro-owned schemas.

### 5.4 Policies

The Policies domain owns:

- policy document validation;
- immutable policy versions;
- scope matching;
- deterministic merge behavior;
- effective-policy snapshots;
- policy explanation for the UI.

Policy scopes are applied in this order:

1. built-in safe defaults;
2. global;
3. repository groups by configured priority;
4. repository;
5. target-branch pattern;
6. pull request override;
7. run override.

Within one scope, YAML is applied first and an explicit UI-managed overlay is applied second.

Every policy field declares one merge strategy in the policy schema. Supported strategies are:

- replace;
- deep merge;
- append with identity-based deduplication;
- minimum wins;
- maximum wins;
- deny wins.

Unknown fields and fields without a declared merge strategy are invalid. Security constraints, external-effect permissions, secret rules, and emergency-stop state use deny-wins semantics. Pull request and run overrides may change only schema fields explicitly marked as overrideable.

Policy activation is transactional. An invalid file or UI change does not replace the latest valid active version. Every run stores the IDs and hashes of all policy versions and its resulting effective-policy snapshot.

### 5.5 Context

The Context domain assembles:

- pull request metadata;
- base and head revisions;
- changed files and diff;
- repository group and policy context;
- existing reviews and unresolved comments;
- CI state;
- extracted Jira keys;
- Jira work-item details;
- available repository guidance;
- missing-context and redaction manifests.

Ticket keys are extracted from explicit pull request links, title, branch name, description, and commit messages in that priority order. Duplicate keys are collapsed. All resolved tickets may be included, while the highest-ranked key is marked primary.

Context assembly produces an immutable manifest containing:

- every included artifact and its content hash;
- every unavailable artifact and failure reason;
- every redaction performed;
- total size and truncation decisions;
- the effective policy snapshot.

Missing Jira data adds an incomplete-context warning. Missing pull request metadata, head revision, or diff stops the run because review correctness cannot be established.

### 5.6 Workspaces

The Workspace domain creates one ephemeral checkout for each review run.

The checkout is fixed to the recorded pull request head revision. Agent context is written to a dedicated sibling context directory, never into the repository tree. The checkout and context directory become read-only before analysis starts.

The workspace manager records:

- repository canonical reference;
- base revision;
- head revision;
- acquisition commands;
- acquisition output and exit status;
- workspace path;
- creation and cleanup timestamps.

Successful and rejected runs delete workspaces when the run reaches a terminal state. Failed runs retain them for 24 hours by default for local diagnosis, then delete them. Retention is configurable.

### 5.7 Pipeline Runtime

The Pipeline domain implements a persisted stage graph, not an in-memory-only job queue.

The review graph is:

1. intake;
2. review fingerprint and deduplication;
3. policy snapshot;
4. work-item resolution;
5. context assembly;
6. workspace creation;
7. deterministic risk classification;
8. analyzer fan-out;
9. finding validation and normalization;
10. synthesis;
11. proposal validation;
12. approval wait;
13. effect validation;
14. effect application;
15. follow-up registration;
16. cleanup.

Stage rows contain status, attempt, timeout, lease owner, lease expiry, input references, output references, and error details. Workers claim ready stages in short SQLite transactions. Expired leases become eligible for recovery. Completed stage outputs are immutable.

The runtime uses bounded concurrency. The default allows two analyzer subprocesses at once, while policy may lower or raise the limit within configured local resource bounds.

Run states are:

- discovered;
- queued;
- running;
- awaiting approval;
- approved;
- rejected;
- applying;
- applied;
- stale;
- failed;
- dead letter;
- cancelled.

State handling MUST be exhaustive in Elixir and in TypeScript consumers.

### 5.8 AI Runtime

The AI Runtime domain is an ACP client. It does not contain Cursor- or Pi-specific domain logic.

An agent profile declares:

- profile ID and version;
- executable and arguments;
- ACP protocol version;
- authentication preflight;
- supported session capabilities;
- read-only mode configuration;
- required sandbox files;
- environment allowlist;
- startup, turn, and shutdown timeouts.

The first profiles are:

- Cursor Agent using native `agent acp`;
- Pi using `pi-acp`.

Each analyzer receives its own session and the same immutable context snapshot. Analyzer sessions cannot share conversational memory. The synthesizer receives only normalized findings, the effective review policy, and the context manifest; it does not receive unvalidated analyzer prose as privileged instructions.

The default analyzers are:

- correctness and regression risk, required;
- security and data exposure, required;
- tests and test quality, required;
- maintainability and repository consistency, advisory;
- architecture and API compatibility, advisory.

Every analyzer requests the common structured finding schema:

```yaml
findings:
  - id: string
    severity: blocker | high | medium | low | nit | info
    confidence: high | medium | low
    category: string
    file: string | null
    line: integer | null
    summary: string
    details: string
    recommendation: string
    evidence: string
    requires_human_judgment: boolean
summary: string
```

The runtime validates parsed output against the schema. It also verifies file paths against the pull request, checks line references against the changed diff, enforces enum values and length limits, and rejects duplicate IDs.

Invalid output receives one repair turn containing only validation errors and the invalid structured payload. If repair fails:

- a required analyzer failure prevents approval;
- an advisory analyzer failure adds an incomplete-analysis warning and allows the pipeline to continue.

All prompts, ACP events, tool calls, outputs, model metadata exposed by the agent, and validation results are traceable to the run.

### 5.9 Findings and Proposals

The Findings domain:

- normalizes analyzer results;
- groups equivalent findings;
- removes findings already covered by existing human or Maestro comments;
- enforces severity and confidence policy;
- verifies changed-file relevance;
- applies comment-count and ignored-path controls.

The synthesis pass produces:

- a concise summary;
- a recommended GitHub review state;
- severity counts;
- selected inline comment candidates;
- general comments;
- missing-context and incomplete-analysis warnings;
- policy, runtime, analyzer, and generation metadata.

The result is persisted as proposal revision 1. Editing creates a new immutable revision. Previous revisions remain available for comparison and audit.

### 5.10 Approvals

The Approval domain supports:

- approve as-is;
- edit and approve;
- partial approval of inline comments;
- reject with an optional reason;
- request regeneration;
- mark not useful;
- cancel when stale.

The human MUST explicitly choose or confirm the final GitHub review state. AI recommendations never become effects by themselves.

An approval records:

- proposal and revision IDs;
- local approver identity;
- decision;
- selected findings and comments;
- final review state;
- edited content;
- rationale, when supplied;
- policy snapshot;
- timestamp.

The local approver identity is the Maestro installation identity plus the operating-system username captured at first setup. This is an audit identity, not a multi-user authorization system.

### 5.11 Effects

The Effect domain is the only domain allowed to request mutating connector capabilities.

Before posting, it MUST verify:

- emergency stop is disabled;
- the decision is an approval for the current proposal revision;
- the selected effect is allowed by the captured policy and current safety policy;
- the pull request is still open;
- the external head revision equals the reviewed head revision;
- inline paths and lines are still valid;
- no matching effect has already been applied.

The formal GitHub review contains the approved summary, selected inline comments, and the human-selected state.

Each review body includes a hidden Maestro effect marker. The marker and local effect ID support reconciliation when GitHub accepted a request but the local process did not receive a definitive response.

Effect lifecycle states are:

- proposed;
- validated;
- authorized;
- applying;
- applied;
- uncertain;
- failed;
- reconciled.

An uncertain effect is queried and reconciled before retry. Maestro MUST NOT blindly repeat an uncertain mutation.

### 5.12 Follow-Up

Later manual or scheduled scans compare the stored pull request conversation state with GitHub.

The MVP detects:

- new head revisions;
- replies to posted review comments;
- comment resolution where available;
- changed CI state;
- merge;
- closure.

New commits create a new review opportunity. Replies and CI changes appear in the run history and attention queue. The MVP does not autonomously answer comments or mutate Jira.

## 6. Persistence

### 6.1 SQLite

SQLite runs with foreign keys enabled and write-ahead logging. Migrations are owned by the Elixir release.

The required logical records are:

- repositories;
- repository groups and memberships;
- scan schedules;
- external subjects and latest snapshots;
- normalized events;
- policy documents and policy versions;
- pipeline runs and stage runs;
- context manifests and artifact references;
- workspace leases;
- AI sessions and trace references;
- analyzer results;
- findings;
- proposals and proposal revisions;
- decisions;
- effects;
- follow-up cursors;
- audit entries;
- installation settings.

Events, policy versions, completed stage outputs, proposal revisions, decisions, effects, and audit entries are append-only. Mutable status columns are operational projections and do not replace historical records.

### 6.2 Artifact Store

Large diffs, context payloads, prompts, ACP traces, and model outputs are stored in a content-addressed local artifact directory. SQLite stores their hashes, media types, sizes, sensitivity classifications, and retention deadlines.

Application data uses the platform-appropriate per-user data directory:

- macOS: `~/Library/Application Support/Maestro`;
- Linux: the XDG data directory, normally `~/.local/share/maestro`.

Directories use owner-only permissions. Maestro relies on operating-system disk protection for encryption at rest in the MVP.

Default retention is:

- workspaces: immediate cleanup after normal terminal states, 24 hours after failure;
- raw context, diffs, prompts, and AI outputs: 30 days;
- normalized events, proposals, decisions, effects, and audit entries: retained until explicit user deletion.

Retention is configurable. Deleting retained content creates an audit entry.

## 7. API and React Interface

### 7.1 Local Session

Phoenix binds to loopback by default.

At first start, Maestro generates a local session secret. The launcher opens a URL containing a short-lived bootstrap token. Phoenix exchanges that token for an HttpOnly, Secure-when-applicable, SameSite cookie and redirects to a clean URL.

State-changing requests require CSRF protection. The server rejects non-loopback hosts unless an explicit development-only override is enabled.

### 7.2 API Contract

Phoenix exposes a versioned JSON API described by OpenAPI. The React project generates strict TypeScript API types and clients from that document.

The API covers:

- capabilities and onboarding;
- repositories and groups;
- scan schedules;
- policy documents, overlays, effective policy, and policy explanations;
- review opportunities;
- runs, stages, logs, artifacts, and failures;
- proposals and proposal revisions;
- decisions;
- effects;
- audit records;
- emergency-stop state.

Normal reads and commands use HTTP. Server-sent events provide one-way updates for run progress, pending approvals, and failures. Every event sent to the UI references already-persisted state.

Proposal edits use revision numbers. A stale revision receives a conflict response and cannot be approved.

Pull request, Jira, analyzer, and audit text is rendered as untrusted content. The UI sanitizes supported Markdown, does not render raw HTML, and does not execute content-provided URLs or scripts.

### 7.3 Required Screens

The React MVP contains:

1. onboarding and external-tool capability checks;
2. review-opportunity dashboard;
3. pending-approval queue;
4. run detail and stage timeline;
5. proposal review and editor;
6. repository, group, and schedule configuration;
7. policy editor and effective-policy inspector;
8. failure and dead-letter view;
9. audit history;
10. emergency-stop control.

The proposal editor displays:

- pull request metadata and reviewed head revision;
- linked Jira work items;
- risk classification;
- available and missing context;
- analyzer status;
- findings grouped by severity and file;
- existing comment matches;
- original and edited proposal revisions;
- per-comment approval controls;
- final review-state selector;
- explicit final confirmation.

## 8. Reliability and Failure Semantics

All failures are typed and persisted with a safe user-facing message and diagnostic details.

Default behavior is:

- transient connector and stage failures use bounded exponential backoff;
- authentication and unsupported-version failures do not retry automatically;
- every stage has a timeout;
- repeated failures enter dead letter after the stage-specific attempt limit;
- users may retry, cancel, or inspect dead-letter work;
- cancellation terminates active subprocesses and records partial artifacts;
- graceful shutdown stops claiming work, allows a bounded drain period, and releases or expires leases;
- restart resumes from the latest completed stage;
- conflicting active runs for the same repository, pull request, head revision, and policy snapshot are rejected;
- SQLite busy responses use short bounded retries and surface persistent contention.

The review fingerprint includes:

- repository identity;
- pull request identity;
- head revision;
- normalized diff hash;
- effective policy hash;
- analyzer profile and prompt-template versions.

The same fingerprint cannot create more than one active review run. An applied effect cannot be repeated for the same approved proposal revision.

## 9. Security

### 9.1 Process Separation

GitHub, Jira, and AI subprocesses receive separate environment allowlists.

AI subprocesses MUST NOT receive:

- GitHub tokens;
- Jira tokens;
- connector configuration containing secrets;
- the complete parent environment;
- writable access to the Maestro data directory.

The connector layer reads connector authentication from the existing CLI authentication mechanism. Secrets are never copied into policies or context artifacts.

### 9.2 Agent Sandbox

ACP agents run with:

- a read-only workspace;
- a dedicated writable temporary directory only when required by the runtime;
- read-only agent tools;
- rejected write and arbitrary terminal permission requests;
- no connector credentials;
- no access to Maestro's SQLite database or artifact store;
- process and turn timeouts;
- output limits.

The macOS launcher uses an enforced platform sandbox profile. The Linux launcher uses a Bubblewrap-based profile. If the required sandbox capability is unavailable, the agent profile is unhealthy and review execution is blocked. There is no silent unsandboxed fallback.

Cursor sessions use an ACP read-only mode and workspace-readonly sandbox policy. Pi is configured with read, grep, find, and list tools only. OS-level restrictions remain authoritative even if an agent configuration is incorrect.

Model-provider network access remains available to the configured agent. The MVP does not claim general outbound network isolation; it limits exposed credentials and filesystem capabilities so the agent cannot reuse connector authority.

### 9.3 Untrusted Repository Content

Repository files, pull request text, comments, work items, diffs, and repository-owned agent configuration are untrusted input.

Agent profiles MUST disable automatic loading of repository-provided:

- agent instruction files;
- Cursor rules;
- MCP configuration;
- hooks;
- extensions;
- skills;
- executable project configuration.

If an agent runtime cannot disable those sources, its profile is unhealthy and MUST NOT run. Maestro-provided prompts and context manifests are the only instruction sources. Repository guidance requested by review policy is labeled and delimited as evidence, not treated as runtime instruction.

Analyzer output remains untrusted until schema and semantic validation succeeds. No analyzer or synthesizer output can directly invoke an external effect.

### 9.4 Redaction

Before AI execution, the context assembler applies policy-driven redaction to:

- known secret formats;
- credentials and tokens;
- environment files;
- configured private paths;
- configured personal or customer identifiers.

The manifest records that a redaction occurred without preserving the secret value.

### 9.5 External Effect Safety

Emergency stop is persisted and checked when an effect is proposed and immediately before it is applied.

Approved content is revalidated for:

- secret patterns;
- internal diagnostic content;
- valid files and lines;
- configured size limits;
- allowed tone and format;
- current head revision.

No API or UI route posts directly to GitHub. Every mutation passes through a persisted decision and the Effect domain.

## 10. Observability and Audit

Structured logs include:

- timestamp;
- severity;
- correlation ID;
- run and stage IDs;
- connector or agent profile;
- event type;
- safe error code.

The UI run timeline is generated from persisted stage transitions and audit records.

Initial metrics include:

- scans completed;
- review opportunities found;
- duplicate runs avoided;
- proposals generated;
- required and advisory analyzer failures;
- approval, edit, rejection, and regeneration counts;
- approval latency;
- effects applied, failed, and reconciled;
- run duration by stage.

Audit entries include:

- actor;
- action;
- target;
- triggering event;
- run;
- policy snapshot;
- proposal revision;
- decision;
- effect;
- external result;
- timestamp.

Audit entries form an integrity hash chain. This detects accidental or partial record modification but does not claim resistance to a local administrator who can rewrite the database and application files. Strong externally anchored audit signing is deferred to a managed deployment.

## 11. Testing Strategy

### 11.1 Elixir Unit Tests

Unit tests cover:

- event normalization and idempotency;
- work-item key extraction and ranking;
- every policy-field merge strategy;
- group-priority validation;
- effective-policy determinism;
- risk classification;
- finding schema and line validation;
- finding deduplication;
- run and effect state transitions;
- retention decisions;
- redaction.

Property-based tests SHOULD cover policy determinism, event deduplication, and idempotency-key stability.

### 11.2 Connector and ACP Contract Tests

Contract tests use recorded machine-readable fixtures for:

- supported `gh` versions;
- supported `acli` versions;
- Cursor ACP initialization, session, permission, update, cancel, and completion messages;
- `pi-acp` initialization, session, update, cancel, and completion messages.

Malformed output, process crashes, timeout, oversized output, missing capability, and authentication failure are tested explicitly.

### 11.3 Pipeline Integration Tests

Integration tests run against temporary SQLite databases and fake connector and AI adapters.

They verify:

- stage persistence;
- analyzer fan-out and synthesis join;
- bounded concurrency;
- crash and restart recovery;
- lease expiry;
- required versus advisory analyzer failure;
- missing Jira degradation;
- stale-head rejection;
- emergency stop;
- duplicate-run prevention;
- duplicate-effect prevention;
- uncertain-effect reconciliation.

### 11.4 React Tests

React tests use strict TypeScript, component tests, and accessibility assertions.

They cover:

- capability setup;
- dashboard states;
- run progress;
- missing-context and analyzer warnings;
- proposal revision comparison;
- partial approval;
- final review-state selection;
- stale revision conflicts;
- failure and emergency-stop behavior.

### 11.5 End-to-End Tests

The primary end-to-end test starts the packaged application with fake `gh`, `acli`, and ACP executables placed first on `PATH`.

It exercises:

1. configure a repository and schedule;
2. run a manual scan;
3. discover a pull request;
4. resolve Jira;
5. complete five analyzer passes;
6. synthesize a proposal;
7. edit the summary;
8. reject selected inline comments;
9. choose the final review state;
10. approve;
11. record exactly one GitHub review effect;
12. display complete audit history.

Additional end-to-end cases cover changed-head invalidation, rejection, failed required analysis, emergency stop, and restart during analysis.

### 11.6 Packaging Tests

CI builds and smoke-tests platform-specific OTP releases for supported macOS and Linux architectures.

Each artifact includes:

- Erlang runtime;
- Elixir application;
- SQLite native dependency;
- database migrations;
- compiled React assets;
- default policies;
- launcher.

No Node or Elixir installation is required to run an artifact.

## 12. Build and Distribution

The root build sequence is:

1. verify pinned development tools;
2. install React dependencies from the frozen lockfile;
3. type-check and test React;
4. build React production assets;
5. copy assets into the Phoenix static directory;
6. compile and test Elixir;
7. run database migration checks;
8. build a production OTP release;
9. package the release for the target OS and architecture;
10. run the packaged smoke test.

The installed launcher provides one start command. On startup it:

1. resolves the per-user data directory;
2. validates directory permissions;
3. applies SQLite migrations;
4. validates configured external capabilities;
5. starts Phoenix on loopback;
6. opens the tokenized bootstrap URL when requested;
7. prints a safe local URL and health summary.

## 13. Extension Path

The MVP preserves future extension through Elixir behaviours and versioned metadata, not runtime plugin installation.

Future adapters can implement:

- source control connectors;
- work-item connectors;
- approval channels;
- AI runtime protocols;
- analyzers;
- effect handlers;
- workspace providers.

Future hosted deployment may replace SQLite stage dispatch with a distributed store and queue, but domain events, policy snapshots, stage contracts, proposals, decisions, and effects remain unchanged.

Autonomous posting, if introduced, MUST pass through the same proposal, validation, policy, effect, and audit path. It may replace the human decision only when an explicit automation policy authorizes the exact effect and risk boundary.

## 14. Acceptance Criteria

The MVP design is implemented when all of these are true:

1. A fresh supported machine can run a packaged Maestro release without installing Elixir or Node.
2. Setup detects authenticated `gh`, authenticated `acli`, and at least one healthy ACP agent profile.
3. A user can configure repositories, groups, schedules, and YAML/UI policy layers.
4. Manual and scheduled scans create deduplicated normalized pull request events.
5. One run records an immutable policy snapshot, context manifest, workspace revision, and correlation ID.
6. The five configured analyzers execute through ACP under enforced read-only restrictions.
7. Required analyzer failures block approval; advisory failures are visible.
8. Missing Jira context is visible but does not stop an otherwise valid review.
9. The UI shows a structured proposal and supports editing, partial approval, rejection, and regeneration.
10. The human explicitly chooses the final GitHub review state.
11. A changed pull request head invalidates the approval before posting.
12. An approved proposal produces one and only one formal GitHub review.
13. Emergency stop prevents all GitHub mutations.
14. Restarting during a run resumes from persisted completed stages.
15. Run, AI, policy, approval, effect, and audit history can be inspected in the UI.
16. Unit, contract, integration, end-to-end, sandbox, and packaged-release tests pass on macOS and Linux.

## 15. Design Rationale

This design deliberately avoids separate services, an Elixir umbrella, an external queue, PostgreSQL, and a JavaScript-centric monorepo orchestrator. Those tools solve scaling and deployment problems the local MVP does not have.

The modular boundaries are still explicit:

- providers stop at adapters;
- SQLite owns durable truth;
- events start work;
- policies authorize behavior;
- analyzers return data rather than effects;
- proposals precede decisions;
- decisions precede mutations;
- the Effect domain owns every external side effect.

That is the smallest architecture that supports the complete trusted-review loop while preserving the platform's long-term control-plane model.
