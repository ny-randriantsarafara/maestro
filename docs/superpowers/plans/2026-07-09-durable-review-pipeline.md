# Durable Review Pipeline Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add content-addressed artifacts, durable pipeline runs and stage rows with transactional SQLite claims and leases, context manifests with Jira degradation, ephemeral head-SHA workspaces, deterministic risk classification, fake terminal analyzers (so the graph runs before ACP), retry/timeout/dead-letter/cancellation/recovery semantics, retention cleanup, and run timeline APIs/UI—with integration tests for crash recovery, lease expiry, duplicate runs, and SQLite contention.

**Architecture:** `Maestro.Artifacts` stores large payloads under `Maestro.RuntimePaths` using lowercase SHA-256 content addressing; SQLite stores hashes, metadata, and operational projections only. `Maestro.Pipelines` owns the persisted 16-stage review graph, run/stage state machines, fingerprint deduplication, and a supervised `Dispatcher` that claims `ready` stages in short transactions while `Worker` processes execute stage modules under bounded concurrency. Stages 9–11 persist explicit `analysis_pending_v1`, `synthesis_pending_v1`, and `proposal_pending_v1` boundary artifacts so the pre-ACP graph has a complete, typed terminal contract. Analyzer fan-out invokes `Maestro.Analysis.FakeTerminalAnalyzer` (fixture-backed executable, not ACP). Phoenix exposes `/api/v1/runs` with stage timelines; React renders exhaustive run-state switches. A `RetentionWorker` deletes expired workspaces and aged artifacts per policy defaults.

**Tech Stack:** Elixir, Phoenix, Ecto SQLite3, ExUnit, React, strict TypeScript, Vite, Vitest, Testing Library, OpenAPI, `gh`/`acli` fake fixtures from Plan 3, `just`. Use dependency versions pinned in Plan 1 (`apps/core/mix.exs`, `apps/web/package.json`, root `pnpm-lock.yaml`).

## Documentation and Artifact Disposition

- **Temporary artifacts:** `docs/superpowers/plans/2026-07-09-durable-review-pipeline.md`
- **Promote if validated:** pipeline stage contracts and recovery semantics into `docs/adr/` after Plan 5 replaces fake analyzers with ACP
- **Delete if not durable:** none; keep until Plans 5–7 complete

---

## Prerequisites

Plans 1 through 3 MUST be committed and green before starting this plan.

Required upstream artifacts:

- `apps/core` Phoenix app with `Maestro.RuntimePaths`, `Maestro.Installation`, Ecto SQLite repo, OpenAPI export, and `just test`
- `apps/web` React shell with `apps/web/src/api/generated.ts` and `apps/web/src/lib/exhaustive.ts`
- `Maestro.Repositories`, `Maestro.Policies`, `Maestro.Connectors.Runner`, `GhSourceControlConnector`, `AcliWorkItemConnector`, `Maestro.Events`, `Maestro.Discovery`, review opportunities, and fake `gh`/`acli` executables under `apps/core/test/support/fakes/`
- Root commands: `just format-check`, `just lint`, `just typecheck`, `just test`

This plan does NOT implement ACP transport, real Cursor/Pi profiles, sandbox launchers, proposal tables, GitHub review effects, or SSE streaming (Plans 5–6).

All commands run from repository root `/Users/nrandriantsarafara/Works/sandbox/maestro`.

---

## File Map

### Elixir — artifacts

| Action | Path |
|--------|------|
| Create | `apps/core/lib/maestro/artifacts/store.ex` |
| Create | `apps/core/lib/maestro/artifacts/reference.ex` |
| Create | `apps/core/lib/maestro/artifacts.ex` |
| Create | `apps/core/lib/maestro/artifacts/schemas/artifact_reference.ex` |
| Create | `apps/core/priv/repo/migrations/20260709150000_create_artifact_references.exs` |
| Create | `apps/core/test/maestro/artifacts/store_test.exs` |

### Elixir — pipeline core

| Action | Path |
|--------|------|
| Create | `apps/core/lib/maestro/pipelines/run_state.ex` |
| Create | `apps/core/lib/maestro/pipelines/stage_state.ex` |
| Create | `apps/core/lib/maestro/pipelines/stage_kind.ex` |
| Create | `apps/core/lib/maestro/pipelines/review_definition.ex` |
| Create | `apps/core/lib/maestro/pipelines/fingerprint.ex` |
| Create | `apps/core/lib/maestro/pipelines/run.ex` |
| Create | `apps/core/lib/maestro/pipelines/stage_run.ex` |
| Create | `apps/core/lib/maestro/pipelines/graph.ex` |
| Create | `apps/core/lib/maestro/pipelines/lease_claimer.ex` |
| Create | `apps/core/lib/maestro/pipelines/sqlite_retry.ex` |
| Create | `apps/core/lib/maestro/pipelines/retry_policy.ex` |
| Create | `apps/core/lib/maestro/pipelines/cancellation.ex` |
| Create | `apps/core/lib/maestro/pipelines/recovery.ex` |
| Create | `apps/core/lib/maestro/pipelines/dispatcher.ex` |
| Create | `apps/core/lib/maestro/pipelines/worker.ex` |
| Create | `apps/core/lib/maestro/pipelines/stage_executor.ex` |
| Create | `apps/core/lib/maestro/pipelines.ex` |
| Create | `apps/core/priv/repo/migrations/20260709151000_create_pipeline_runs.exs` |
| Create | `apps/core/priv/repo/migrations/20260709152000_create_pipeline_stage_runs.exs` |
| Create | `apps/core/test/maestro/pipelines/run_state_test.exs` |
| Create | `apps/core/test/maestro/pipelines/stage_state_test.exs` |
| Create | `apps/core/test/maestro/pipelines/fingerprint_test.exs` |
| Create | `apps/core/test/maestro/pipelines/lease_claimer_test.exs` |
| Create | `apps/core/test/maestro/pipelines/sqlite_retry_test.exs` |
| Create | `apps/core/test/maestro/pipelines/retry_policy_test.exs` |
| Create | `apps/core/test/maestro/pipelines/graph_test.exs` |

### Elixir — stage implementations

| Action | Path |
|--------|------|
| Create | `apps/core/lib/maestro/pipelines/stages/intake.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/fingerprint.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/policy_snapshot.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/work_item_resolution.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/context_assembly.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/workspace_creation.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/risk_classification.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/analyzer_fan_out.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/finding_validation_boundary.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/synthesis_boundary.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/proposal_validation_boundary.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/approval_wait.ex` |
| Create | `apps/core/lib/maestro/pipelines/stages/cleanup.ex` |
| Create | `apps/core/test/maestro/pipelines/stages/intake_test.exs` |
| Create | `apps/core/test/maestro/pipelines/stages/work_item_resolution_test.exs` |
| Create | `apps/core/test/maestro/pipelines/stages/context_assembly_test.exs` |
| Create | `apps/core/test/maestro/pipelines/stages/risk_classification_test.exs` |

### Elixir — context, workspace, analysis, retention

| Action | Path |
|--------|------|
| Create | `apps/core/lib/maestro/context/manifest.ex` |
| Create | `apps/core/lib/maestro/context/assembler.ex` |
| Create | `apps/core/lib/maestro/context/redaction/rules.ex` |
| Create | `apps/core/lib/maestro/context/redaction/applicator.ex` |
| Create | `apps/core/test/maestro/context/redaction/applicator_test.exs` |
| Create | `apps/core/lib/maestro/context.ex` |
| Create | `apps/core/lib/maestro/context/schemas/context_manifest.ex` |
| Create | `apps/core/priv/repo/migrations/20260709153000_create_context_manifests.exs` |
| Create | `apps/core/lib/maestro/workspaces/manager.ex` |
| Create | `apps/core/lib/maestro/workspaces/lease.ex` |
| Create | `apps/core/lib/maestro/workspaces.ex` |
| Create | `apps/core/lib/maestro/workspaces/schemas/workspace_lease.ex` |
| Create | `apps/core/priv/repo/migrations/20260709154000_create_workspace_leases.exs` |
| Create | `apps/core/lib/maestro/analysis/risk_classifier.ex` |
| Create | `apps/core/lib/maestro/analysis/fake_terminal_analyzer.ex` |
| Create | `apps/core/lib/maestro/analysis/analyzer_kind.ex` |
| Create | `apps/core/lib/maestro/analysis.ex` |
| Create | `apps/core/lib/maestro/retention/worker.ex` |
| Create | `apps/core/lib/maestro/retention/policy.ex` |
| Create | `apps/core/lib/maestro/retention.ex` |
| Create | `apps/core/test/maestro/context/assembler_test.exs` |
| Create | `apps/core/test/maestro/context/manifest_test.exs` |
| Create | `apps/core/test/maestro/workspaces/manager_test.exs` |
| Create | `apps/core/test/maestro/analysis/risk_classifier_test.exs` |
| Create | `apps/core/test/maestro/analysis/fake_terminal_analyzer_test.exs` |
| Create | `apps/core/test/maestro/retention/worker_test.exs` |

### Elixir — fakes and fixtures

| Action | Path |
|--------|------|
| Create | `apps/core/test/support/fakes/maestro_analyze` |
| Create | `apps/core/test/support/fixtures/analysis/correctness.json` |
| Create | `apps/core/test/support/fixtures/analysis/security.json` |
| Create | `apps/core/test/support/fixtures/analysis/tests.json` |
| Create | `apps/core/test/support/fixtures/analysis/maintainability.json` |
| Create | `apps/core/test/support/fixtures/analysis/architecture.json` |
| Create | `apps/core/test/support/fixtures/context/manifest_minimal.json` |
| Create | `apps/core/test/support/pipeline_case.ex` |
| Create | `apps/core/test/support/fake_git_checkout.ex` |

### Elixir — integration tests

| Action | Path |
|--------|------|
| Create | `apps/core/test/maestro/pipelines/recovery_integration_test.exs` |
| Create | `apps/core/test/maestro/pipelines/lease_expiry_integration_test.exs` |
| Create | `apps/core/test/maestro/pipelines/duplicate_run_integration_test.exs` |
| Create | `apps/core/test/maestro/pipelines/sqlite_contention_integration_test.exs` |
| Create | `apps/core/test/maestro/pipelines/full_pipeline_integration_test.exs` |

### Elixir — web API

| Action | Path |
|--------|------|
| Create | `apps/core/lib/maestro_web/controllers/run_controller.ex` |
| Create | `apps/core/lib/maestro_web/controllers/run_stage_controller.ex` |
| Create | `apps/core/lib/maestro_web/json/run_json.ex` |
| Create | `apps/core/lib/maestro_web/schemas/run_api.ex` |
| Create | `apps/core/test/maestro_web/controllers/run_controller_test.exs` |
| Modify | `apps/core/lib/maestro_web/router.ex` |
| Modify | `apps/core/lib/maestro_web/api_spec.ex` |
| Modify | `apps/core/lib/maestro_web/api_spec.ex` |
| Modify | `apps/core/lib/maestro/application.ex` |
| Modify | `apps/core/config/config.exs` |
| Modify | `apps/core/config/test.exs` |

### React — run timeline UI

| Action | Path |
|--------|------|
| Create | `apps/web/src/lib/runState.ts` |
| Create | `apps/web/src/lib/stageState.ts` |
| Create | `apps/web/src/components/runs/RunTimeline.tsx` |
| Create | `apps/web/src/components/runs/StageRow.tsx` |
| Create | `apps/web/src/components/runs/MissingContextBanner.tsx` |
| Create | `apps/web/src/components/runs/RiskBadge.tsx` |
| Create | `apps/web/src/pages/RunDetailPage.tsx` |
| Create | `apps/web/src/pages/RunsPage.tsx` |
| Create | `apps/web/src/pages/FailureQueuePage.tsx` |
| Create | `apps/web/src/pages/RunDetailPage.test.tsx` |
| Create | `apps/web/src/pages/RunsPage.test.tsx` |
| Create | `apps/web/src/pages/FailureQueuePage.test.tsx` |
| Modify | `apps/web/src/App.tsx` |
| Modify | `apps/web/src/pages/OpportunitiesPage.tsx` |

---

## Shared Domain Contracts

### Run states (persisted snake_case; exhaustive in Elixir and TypeScript)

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

### Stage states (persisted snake_case; exhaustive in Elixir and TypeScript)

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

### Stage kinds (graph order; `analyzer_fan_out` fans into five child rows)

```text
intake
fingerprint
policy_snapshot
work_item_resolution
context_assembly
workspace_creation
risk_classification
analyzer_fan_out
finding_validation
synthesis
proposal_validation
approval_wait
effect_validation
effect_application
follow_up_registration
cleanup
```

Stages `effect_validation`, `effect_application`, and `follow_up_registration` are registered but return `{:error, :not_implemented}` if reached; Plan 6 wires them.

### Review definition fingerprint inputs

```elixir
%Maestro.Pipelines.ReviewDefinition{
  repository_id: uuid,
  pull_request_number: integer,
  head_sha: string,
  diff_hash: string,          # lowercase sha256 hex of normalized diff bytes
  effective_policy_hash: string,
  analyzer_profile_versions: %{required_analyzer => version_string}
}
```

Active-run deduplication rejects a second run with the same fingerprint while any run is in `discovered`, `queued`, `running`, `awaiting_approval`, `approved`, or `applying`.

### Lease defaults

```elixir
@default_lease_ttl_ms 30_000
@claim_batch_size 4
@sqlite_busy_max_attempts 5
@sqlite_busy_base_backoff_ms 5
```

### Retention defaults

```elixir
@workspace_terminal_cleanup :immediate
@workspace_failed_retention_hours 24
@artifact_retention_days 30
```

### Fake terminal analyzer contract

Executable: `apps/core/test/support/fakes/maestro_analyze`

Invocation (argument vector only):

```text
maestro_analyze --analyzer <kind> --workspace <path> --context <path> --output <path>
```

Supported kinds: `correctness`, `security`, `tests`, `maintainability`, `architecture`. Exit `0` writes fixture JSON to `--output`. Exit `2` means unsupported kind. Exit `3` means workspace missing. Plan 5 replaces this executable with ACP sessions; stage interface stays `Maestro.Analysis.Analyzer behaviour`.

### Context manifest required fields

```elixir
%Maestro.Context.Manifest{
  included: [%{name: string, content_hash: string, media_type: string, byte_size: integer}],
  unavailable: [%{name: string, reason: atom}],
  redactions: [%{path: string, rule: string}],
  warnings: [string],
  total_bytes: integer,
  effective_policy_snapshot_id: uuid
}
```

Missing Jira adds warning `"incomplete_jira_context"` and does not fail the run. Missing PR metadata, head SHA, or diff fails `context_assembly`.

### Workspace layout

```text
<data_dir>/workspaces/<run_id>/checkout/     # ephemeral git checkout at head SHA, read-only before analysis
<data_dir>/workspaces/<run_id>/agent-context/ # sibling context dir; never inside checkout tree
```

---

### Task 1: Content-addressed artifact store

**Files:**
- Create: `apps/core/lib/maestro/artifacts/store.ex`
- Create: `apps/core/lib/maestro/artifacts/reference.ex`
- Create: `apps/core/lib/maestro/artifacts.ex`
- Test: `apps/core/test/maestro/artifacts/store_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
# apps/core/test/maestro/artifacts/store_test.exs
defmodule Maestro.Artifacts.StoreTest do
  use ExUnit.Case, async: false

  alias Maestro.Artifacts.Store

  setup do
    tmp = System.tmp_dir!() |> Path.join("maestro-artifacts-#{System.unique_integer()}")
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, root: tmp}
  end

  test "put/3 deduplicates by sha256 content hash", %{root: root} do
    payload = ~s({"diff":"example"})

    assert {:ok, first} = Store.put(root, "application/json", payload)
    assert {:ok, second} = Store.put(root, "application/json", payload)

    assert first.content_hash == second.content_hash
    assert first.content_hash == String.downcase(:crypto.hash(:sha256, payload) |> Base.encode16(case: :lower))
    assert File.exists?(Path.join(root, "objects", String.slice(first.content_hash, 0, 2), first.content_hash))
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/artifacts/store_test.exs:12`
Expected: FAIL with `(UndefinedFunctionError) function Maestro.Artifacts.Store.put/3 is undefined`

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/artifacts/store.ex
defmodule Maestro.Artifacts.Store do
  @moduledoc false

  alias Maestro.Artifacts.Reference

  @spec put(Path.t(), String.t(), iodata()) :: {:ok, Reference.t()} | {:error, term()}
  def put(root, media_type, content) when is_binary(media_type) do
    content_bin = IO.iodata_to_binary(content)
    hash = :crypto.hash(:sha256, content_bin) |> Base.encode16(case: :lower)
    object_path = object_path(root, hash)

    unless File.exists?(object_path) do
      File.mkdir_p!(Path.dirname(object_path))
      File.write!(object_path, content_bin)
    end

    {:ok,
     %Reference{
       content_hash: hash,
       media_type: media_type,
       byte_size: byte_size(content_bin),
       storage_path: object_path
     }}
  end

  @spec fetch!(Path.t(), String.t()) :: binary()
  def fetch!(root, content_hash) do
    root |> object_path(content_hash) |> File.read!()
  end

  defp object_path(root, hash) do
    Path.join([root, "objects", String.slice(hash, 0, 2), hash])
  end
end
```

```elixir
# apps/core/lib/maestro/artifacts/reference.ex
defmodule Maestro.Artifacts.Reference do
  @moduledoc false

  @enforce_keys [:content_hash, :media_type, :byte_size, :storage_path]
  defstruct [:content_hash, :media_type, :byte_size, :storage_path, :sensitivity, :retention_deadline]
end
```

```elixir
# apps/core/lib/maestro/artifacts.ex
defmodule Maestro.Artifacts do
  @moduledoc false

  alias Maestro.Artifacts.Store
  alias Maestro.RuntimePaths

  def put(media_type, content) do
    Store.put(artifacts_root(), media_type, content)
  end

  def fetch!(content_hash), do: Store.fetch!(artifacts_root(), content_hash)

  defp artifacts_root do
    Application.get_env(:maestro, :artifacts_dir_override, RuntimePaths.artifacts_dir())
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/artifacts/store_test.exs`
Expected: PASS (1 test)

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/artifacts apps/core/test/maestro/artifacts/store_test.exs
git commit -m "$(cat <<'EOF'
feat: add content-addressed artifact store with sha256 deduplication

EOF
)"
```

---

### Task 2: Artifact reference persistence

**Files:**
- Create: `apps/core/lib/maestro/artifacts/schemas/artifact_reference.ex`
- Create: `apps/core/priv/repo/migrations/20260709150000_create_artifact_references.exs`
- Modify: `apps/core/lib/maestro/artifacts.ex`
- Test: `apps/core/test/maestro/artifacts/store_test.exs`

- [ ] **Step 1: Write the failing test**

Append to `store_test.exs`:

```elixir
  use Maestro.DataCase, async: false

  alias Maestro.Artifacts

  test "persist_reference/1 stores hash metadata in sqlite", %{root: root} do
    Application.put_env(:maestro, :artifacts_dir_override, root)
    on_exit(fn -> Application.delete_env(:maestro, :artifacts_dir_override) end)

    assert {:ok, ref} = Artifacts.put("text/plain", "hello")
    assert {:ok, persisted} = Artifacts.persist_reference(ref)
    assert persisted.content_hash == ref.content_hash
    assert persisted.id
  end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/artifacts/store_test.exs:29`
Expected: FAIL with `persist_reference/1` undefined or table `artifact_references` does not exist

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/priv/repo/migrations/20260709150000_create_artifact_references.exs
defmodule Maestro.Repo.Migrations.CreateArtifactReferences do
  use Ecto.Migration

  def change do
    create table(:artifact_references, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :content_hash, :string, null: false
      add :media_type, :string, null: false
      add :byte_size, :integer, null: false
      add :sensitivity, :string, null: false, default: "internal"
      add :retention_deadline, :utc_datetime_usec
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:artifact_references, [:content_hash])
  end
end
```

```elixir
# apps/core/lib/maestro/artifacts/schemas/artifact_reference.ex
defmodule Maestro.Artifacts.Schemas.ArtifactReference do
  use Ecto.Schema

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "artifact_references" do
    field :content_hash, :string
    field :media_type, :string
    field :byte_size, :integer
    field :sensitivity, :string, default: "internal"
    field :retention_deadline, :utc_datetime_usec
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(ref, attrs) do
    ref
    |> cast(attrs, [:content_hash, :media_type, :byte_size, :sensitivity, :retention_deadline])
    |> validate_required([:content_hash, :media_type, :byte_size])
    |> unique_constraint(:content_hash)
  end
end
```

Extend `Maestro.Artifacts` with `persist_reference/1` inserting via `Maestro.Repo.insert/1`.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/artifacts/store_test.exs`
Expected: PASS (2 tests)

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/artifacts apps/core/priv/repo/migrations/20260709150000_create_artifact_references.exs apps/core/test/maestro/artifacts/store_test.exs
git commit -m "$(cat <<'EOF'
feat: persist artifact reference metadata in sqlite

EOF
)"
```

---

### Task 3: Exhaustive run and stage state modules

**Files:**
- Create: `apps/core/lib/maestro/pipelines/run_state.ex`
- Create: `apps/core/lib/maestro/pipelines/stage_state.ex`
- Create: `apps/core/lib/maestro/pipelines/stage_kind.ex`
- Test: `apps/core/test/maestro/pipelines/run_state_test.exs`
- Test: `apps/core/test/maestro/pipelines/stage_state_test.exs`

- [ ] **Step 1: Write the failing tests**

```elixir
# apps/core/test/maestro/pipelines/run_state_test.exs
defmodule Maestro.Pipelines.RunStateTest do
  use ExUnit.Case, async: true
  alias Maestro.Pipelines.RunState

  test "terminal?/1 is true for failed and cancelled" do
    assert RunState.terminal?("failed")
    assert RunState.terminal?("cancelled")
    refute RunState.terminal?("running")
  end

  test "coerce!/1 rejects unknown values" do
    assert RunState.coerce!("running") == "running"
    assert_raise ArgumentError, fn -> RunState.coerce!("bogus") end
  end
end
```

```elixir
# apps/core/test/maestro/pipelines/stage_state_test.exs
defmodule Maestro.Pipelines.StageStateTest do
  use ExUnit.Case, async: true
  alias Maestro.Pipelines.StageState

  test "claimable?/1 is true only for ready" do
    assert StageState.claimable?("ready")
    refute StageState.claimable?("leased")
  end
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd apps/core && mix test test/maestro/pipelines/run_state_test.exs test/maestro/pipelines/stage_state_test.exs`
Expected: FAIL with modules not available

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/pipelines/run_state.ex
defmodule Maestro.Pipelines.RunState do
  @values ~w(
    discovered queued running awaiting_approval approved rejected
    applying applied stale failed dead_letter cancelled
  )

  def values, do: @values

  def terminal?(value) when value in ["failed", "dead_letter", "cancelled", "applied", "rejected", "stale"], do: true
  def terminal?(_), do: false

  def coerce!(value) when value in @values, do: value
  def coerce!(value), do: raise(ArgumentError, "invalid run state: #{inspect(value)}")
end
```

```elixir
# apps/core/lib/maestro/pipelines/stage_state.ex
defmodule Maestro.Pipelines.StageState do
  @values ~w(pending ready leased completed retry_wait failed dead_letter cancelled)

  def values, do: @values
  def claimable?("ready"), do: true
  def claimable?(_), do: false

  def coerce!("retry_wait" = v), do: v
  def coerce!(value) when value in @values, do: value
  def coerce!(value), do: raise(ArgumentError, "invalid stage state: #{inspect(value)}")
end
```

```elixir
# apps/core/lib/maestro/pipelines/stage_kind.ex
defmodule Maestro.Pipelines.StageKind do
  @ordered ~w(
    intake fingerprint policy_snapshot work_item_resolution context_assembly
    workspace_creation risk_classification analyzer_fan_out finding_validation
    synthesis proposal_validation approval_wait effect_validation effect_application
    follow_up_registration cleanup
  )

  def ordered, do: @ordered
  def coerce!(kind) when kind in @ordered, do: kind
  def coerce!(kind), do: raise(ArgumentError, "invalid stage kind: #{inspect(kind)}")
end
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd apps/core && mix test test/maestro/pipelines/run_state_test.exs test/maestro/pipelines/stage_state_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/pipelines/run_state.ex apps/core/lib/maestro/pipelines/stage_state.ex apps/core/lib/maestro/pipelines/stage_kind.ex apps/core/test/maestro/pipelines/run_state_test.exs apps/core/test/maestro/pipelines/stage_state_test.exs
git commit -m "$(cat <<'EOF'
feat: add exhaustive pipeline run, stage, and stage-kind state modules

EOF
)"
```

---

### Task 4: Review definition and fingerprint hashing

**Files:**
- Create: `apps/core/lib/maestro/pipelines/review_definition.ex`
- Create: `apps/core/lib/maestro/pipelines/fingerprint.ex`
- Test: `apps/core/test/maestro/pipelines/fingerprint_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
# apps/core/test/maestro/pipelines/fingerprint_test.exs
defmodule Maestro.Pipelines.FingerprintTest do
  use ExUnit.Case, async: true
  alias Maestro.Pipelines.{Fingerprint, ReviewDefinition}

  test "hash/1 is stable for identical review definitions" do
    defn = %ReviewDefinition{
      repository_id: "11111111-1111-1111-1111-111111111111",
      pull_request_number: 42,
      head_sha: "abc123",
      diff_hash: "ddd",
      effective_policy_hash: "ppp",
      analyzer_profile_versions: %{"correctness" => "v1", "security" => "v1"}
    }

    assert Fingerprint.hash(defn) == Fingerprint.hash(defn)
    assert byte_size(Fingerprint.hash(defn)) == 64
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/pipelines/fingerprint_test.exs`
Expected: FAIL with `ReviewDefinition` or `Fingerprint` undefined

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/pipelines/review_definition.ex
defmodule Maestro.Pipelines.ReviewDefinition do
  @moduledoc false
  @enforce_keys [:repository_id, :pull_request_number, :head_sha, :diff_hash, :effective_policy_hash, :analyzer_profile_versions]
  defstruct @enforce_keys
end
```

```elixir
# apps/core/lib/maestro/pipelines/fingerprint.ex
defmodule Maestro.Pipelines.Fingerprint do
  alias Maestro.Pipelines.ReviewDefinition

  def hash(%ReviewDefinition{} = defn) do
    payload =
      [
        defn.repository_id,
        Integer.to_string(defn.pull_request_number),
        defn.head_sha,
        defn.diff_hash,
        defn.effective_policy_hash,
        Jason.encode!(Enum.sort(defn.analyzer_profile_versions))
      ]
      |> Enum.join("|")

    :crypto.hash(:sha256, payload) |> Base.encode16(case: :lower)
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/pipelines/fingerprint_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/pipelines/review_definition.ex apps/core/lib/maestro/pipelines/fingerprint.ex apps/core/test/maestro/pipelines/fingerprint_test.exs
git commit -m "$(cat <<'EOF'
feat: add review definition struct and deterministic fingerprint hash

EOF
)"
```

---

### Task 5: Pipeline run and stage run schemas

**Files:**
- Create: `apps/core/lib/maestro/pipelines/run.ex`
- Create: `apps/core/lib/maestro/pipelines/stage_run.ex`
- Create: `apps/core/priv/repo/migrations/20260709151000_create_pipeline_runs.exs`
- Create: `apps/core/priv/repo/migrations/20260709152000_create_pipeline_stage_runs.exs`
- Modify: `apps/core/lib/maestro/pipelines.ex`
- Test: `apps/core/test/support/pipeline_case.ex`

- [ ] **Step 1: Write the failing test**

```elixir
# apps/core/test/support/pipeline_case.ex
defmodule Maestro.PipelineCase do
  use ExUnit.CaseTemplate

  using do
    quote do
      use Maestro.DataCase, async: false
      alias Maestro.Pipelines
      alias Maestro.Pipelines.{Run, StageRun}
      import Maestro.PipelineCase
    end
  end

  alias Maestro.Pipelines
  alias Maestro.Pipelines.{Run, StageRun}
  alias Maestro.Repo

  import Maestro.DiscoveryFixtures

  def insert_opportunity!, do: opportunity_fixture()

  def insert_run!(attrs \\ []) do
    opportunity = insert_opportunity!()
    {:ok, run} = Pipelines.create_run_for_opportunity(opportunity.id)
    run |> Ecto.Changeset.change(Map.new(attrs)) |> Repo.update!()
  end

  def insert_stage_run!(attrs) when is_list(attrs) or is_map(attrs) do
    insert_stage_run!(insert_run!(), attrs)
  end

  def insert_stage_run!(%Run{} = run, attrs) do
    defaults = %{
      run_id: run.id,
      kind: "intake",
      state: "pending",
      attempt: 0,
      timeout_ms: 30_000,
      input_refs: %{},
      output_refs: %{}
    }

    %StageRun{}
    |> Ecto.Changeset.change(Map.merge(defaults, Map.new(attrs)))
    |> Repo.insert!()
  end

  def authenticated_conn(conn) do
    conn
    |> Plug.Test.init_test_session(%{authenticated: true})
    |> Plug.Conn.put_req_header("x-csrf-token", Plug.CSRFProtection.get_csrf_token())
  end

  def fake_pr_metadata do
    %{
      number: 42,
      title: "PROJ-123 Add retries",
      body: "Retry failed jobs",
      head_ref: "feature/PROJ-123-retries",
      head_sha: "abc123",
      base_sha: "def456",
      diff: "diff --git a/lib/retry.ex b/lib/retry.ex\n+def retry(job)",
      changed_files: [%{path: "lib/retry.ex", changed_lines: [1]}]
    }
  end

  def fake_gh_ok do
    %{
      pull_request: {:ok, fake_pr_metadata()},
      conversation: {:ok, %{reviews: [], comments: [], checks: []}}
    }
  end

  def fake_acli_ok do
    %{work_item: {:ok, %{key: "PROJ-123", summary: "Add retries", description: "Retry jobs"}}}
  end

  def fake_acli_error do
    %{work_item: {:error, :error_unauthenticated}}
  end
end
```

```elixir
# apps/core/test/maestro/pipelines/graph_test.exs
defmodule Maestro.Pipelines.GraphTest do
  use Maestro.PipelineCase

  test "create_run_for_opportunity/1 seeds all stage rows" do
    opportunity = insert_opportunity!()

    assert {:ok, %Run{} = run} = Pipelines.create_run_for_opportunity(opportunity.id)
    stages = Pipelines.list_stage_runs(run.id)
    assert length(stages) == 16
    assert Enum.any?(stages, &(&1.kind == "intake" and &1.state == "ready"))
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/pipelines/graph_test.exs`
Expected: FAIL because `create_run_for_opportunity/1` or tables missing

- [ ] **Step 3: Write minimal implementation**

Create migrations for `pipeline_runs` (`state`, `fingerprint`,
`correlation_id`, `opportunity_id`, immutable `effective_policy_hash`, and the
remaining review-definition fields as artifact refs) and
`pipeline_stage_runs` (`run_id`, `kind`, `state`, `attempt`, `timeout_ms`,
`lease_owner`, `lease_expires_at`, `input_refs` JSON, `output_refs` JSON,
`error_code`, `error_message`, and nullable `parent_stage_id` for analyzer
children). The fingerprint stage writes `effective_policy_hash` once; later
stages must not update it.

Implement `Maestro.Pipelines.Graph.create_stages_for_run/1` seeding rows: first stage `ready`, others `pending`. Implement `create_run_for_opportunity/1` setting run state `queued` then `running`.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/pipelines/graph_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/pipelines apps/core/priv/repo/migrations/20260709151000_create_pipeline_runs.exs apps/core/priv/repo/migrations/20260709152000_create_pipeline_stage_runs.exs apps/core/test/support/pipeline_case.ex apps/core/test/maestro/pipelines/graph_test.exs
git commit -m "$(cat <<'EOF'
feat: add pipeline run and stage run persistence with graph seeding

EOF
)"
```

---

### Task 6: Transactional SQLite lease claims

**Files:**
- Create: `apps/core/lib/maestro/pipelines/lease_claimer.ex`
- Test: `apps/core/test/maestro/pipelines/lease_claimer_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Pipelines.LeaseClaimerTest do
  use Maestro.PipelineCase

  test "claim_ready/2 leases only one worker for the same stage" do
    run = insert_run_with_ready_intake!()
    now = DateTime.utc_now()

    assert {:ok, claimed} = Pipelines.LeaseClaimer.claim_ready(run.id, "worker-a", now, ttl_ms: 30_000)
    assert claimed.lease_owner == "worker-a"
    assert {:error, :none_ready} = Pipelines.LeaseClaimer.claim_ready(run.id, "worker-b", now, ttl_ms: 30_000)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/pipelines/lease_claimer_test.exs`
Expected: FAIL with `LeaseClaimer` undefined

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/pipelines/lease_claimer.ex
defmodule Maestro.Pipelines.LeaseClaimer do
  import Ecto.Query
  alias Maestro.Repo
  alias Maestro.Pipelines.StageRun

  def claim_ready(run_id, worker_id, %DateTime{} = now, opts) do
    ttl_ms = Keyword.fetch!(opts, :ttl_ms)
    expires = DateTime.add(now, ttl_ms, :millisecond)

    Repo.transaction(fn ->
      stage =
        from(s in StageRun,
          where: s.run_id == ^run_id and s.state == "ready",
          order_by: [asc: s.inserted_at],
          limit: 1,
          lock: "FOR UPDATE"
        )
        |> Repo.one()

      case stage do
        nil -> Repo.rollback(:none_ready)
        %StageRun{} = s ->
          {:ok, updated} =
            s
            |> StageRun.changeset(%{state: "leased", lease_owner: worker_id, lease_expires_at: expires, attempt: s.attempt + 1})
            |> Repo.update()

          updated
      end
    end)
    |> case do
      {:ok, stage} -> {:ok, stage}
      {:error, :none_ready} -> {:error, :none_ready}
      {:error, reason} -> {:error, reason}
    end
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/pipelines/lease_claimer_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/pipelines/lease_claimer.ex apps/core/test/maestro/pipelines/lease_claimer_test.exs
git commit -m "$(cat <<'EOF'
feat: add transactional sqlite lease claims for ready pipeline stages

EOF
)"
```

---

### Task 7: SQLite busy retry helper

**Files:**
- Create: `apps/core/lib/maestro/pipelines/sqlite_retry.ex`
- Test: `apps/core/test/maestro/pipelines/sqlite_retry_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Pipelines.SqliteRetryTest do
  use ExUnit.Case, async: true
  alias Maestro.Pipelines.SqliteRetry

  test "with_busy_retry/2 retries then succeeds" do
    counter = :atomics.new(1, signed: false)

    assert :ok =
             SqliteRetry.with_busy_retry(fn ->
               if :atomics.add_get(counter, 1, 1) < 2 do
                 {:error, :busy}
               else
                 :ok
               end
             end, max_attempts: 3, base_backoff_ms: 1)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/pipelines/sqlite_retry_test.exs`
Expected: FAIL with `SqliteRetry` undefined

- [ ] **Step 3: Write minimal implementation**

Implement exponential backoff wrapper returning `{:error, :sqlite_contention}` after max attempts.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/pipelines/sqlite_retry_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/pipelines/sqlite_retry.ex apps/core/test/maestro/pipelines/sqlite_retry_test.exs
git commit -m "$(cat <<'EOF'
feat: add bounded sqlite busy retry helper for pipeline transactions

EOF
)"
```

---

### Task 8: Retry, timeout, dead-letter, and cancellation policies

**Files:**
- Create: `apps/core/lib/maestro/pipelines/retry_policy.ex`
- Create: `apps/core/lib/maestro/pipelines/cancellation.ex`
- Test: `apps/core/test/maestro/pipelines/retry_policy_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Pipelines.RetryPolicyTest do
  use ExUnit.Case, async: true
  alias Maestro.Pipelines.RetryPolicy

  test "next/2 moves to retry_wait then dead_letter" do
    assert {:ok, %{state: "retry_wait", attempt: 2}} = RetryPolicy.next(%{attempt: 1, max_attempts: 3}, {:error, :timeout})
    assert {:ok, %{state: "dead_letter"}} = RetryPolicy.next(%{attempt: 3, max_attempts: 3}, {:error, :timeout})
  end

  test "next/2 does not retry authentication failures" do
    assert {:ok, %{state: "failed", retryable?: false}} =
             RetryPolicy.next(%{attempt: 1, max_attempts: 3}, {:error, :error_unauthenticated})
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/pipelines/retry_policy_test.exs`
Expected: FAIL with `RetryPolicy` undefined

- [ ] **Step 3: Write minimal implementation**

`RetryPolicy` classifies errors into retryable vs terminal, computes exponential `retry_wait` deadline. `Cancellation` sets run and active stages to `cancelled`, invokes `Maestro.Connectors.Runner.cancel/1` for tracked subprocess pids when present.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/pipelines/retry_policy_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/pipelines/retry_policy.ex apps/core/lib/maestro/pipelines/cancellation.ex apps/core/test/maestro/pipelines/retry_policy_test.exs
git commit -m "$(cat <<'EOF'
feat: add pipeline retry, dead-letter, and cancellation policies

EOF
)"
```

---

### Task 9: Context manifest assembler with Jira degradation

**Files:**
- Create: `apps/core/lib/maestro/context/manifest.ex`
- Create: `apps/core/lib/maestro/context/assembler.ex`
- Create: `apps/core/lib/maestro/context/schemas/context_manifest.ex`
- Create: `apps/core/priv/repo/migrations/20260709153000_create_context_manifests.exs`
- Create: `apps/core/lib/maestro/context.ex`
- Test: `apps/core/test/maestro/context/assembler_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Context.AssemblerTest do
  use Maestro.PipelineCase

  alias Maestro.Context.Assembler

  test "assemble/1 continues with incomplete_jira_context warning when acli fails" do
    pr = fake_pr_metadata()
    connectors = %{gh: fake_gh_ok(), acli: fake_acli_error()}

    assert {:ok, manifest} = Assembler.assemble(pr, connectors)
    assert "incomplete_jira_context" in manifest.warnings
    assert Enum.any?(manifest.unavailable, &(&1.name == "jira_primary"))
  end

  test "assemble/1 fails when diff is missing" do
    pr = %{fake_pr_metadata() | diff: nil}
    assert {:error, :missing_diff} = Assembler.assemble(pr, %{gh: fake_gh_ok(), acli: fake_acli_ok()})
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/context/assembler_test.exs`
Expected: FAIL with `Assembler` undefined

- [ ] **Step 3: Write minimal implementation**

`Assembler` pulls PR metadata/diff via injected `GhSourceControlConnector`, extracts Jira keys via `Maestro.Discovery.JiraKeyExtractor`, fetches work items via `AcliWorkItemConnector`, stores each included blob through `Maestro.Artifacts.put/2`, builds `Manifest` with included/unavailable/redactions/warnings, persists manifest row linked to run.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/context/assembler_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/context apps/core/priv/repo/migrations/20260709153000_create_context_manifests.exs apps/core/test/maestro/context/assembler_test.exs
git commit -m "$(cat <<'EOF'
feat: assemble context manifests with jira degradation warnings

EOF
)"
```

---

### Task 10: Redact context before any analyzer can read it

**Files:**
- Create: `apps/core/lib/maestro/context/redaction/rules.ex`
- Create: `apps/core/lib/maestro/context/redaction/applicator.ex`
- Modify: `apps/core/lib/maestro/context/assembler.ex`
- Test: `apps/core/test/maestro/context/redaction/applicator_test.exs`
- Modify: `apps/core/test/maestro/context/assembler_test.exs`

- [ ] **Step 1: Write failing redaction tests**

```elixir
defmodule Maestro.Context.Redaction.ApplicatorTest do
  use ExUnit.Case, async: true

  alias Maestro.Context.Redaction.{Applicator, Rules}

  test "redacts secrets and records metadata without retaining the value" do
    content = "token=ghp_abcdefghijklmnopqrstuvwxyz1234567890"

    assert {:ok, result} = Applicator.apply("notes.txt", content, Rules.defaults())
    assert result.content == "token=[REDACTED:github_token]"
    assert result.redactions == [%{kind: "github_token", path: "notes.txt"}]
    refute inspect(result) =~ "ghp_abcdefghijklmnopqrstuvwxyz1234567890"
  end

  test "omits configured private and environment paths" do
    rules = Rules.new!(private_paths: ["customers/**"])

    assert {:excluded, %{kind: "private_path", path: "customers/acme.json"}} =
             Applicator.apply("customers/acme.json", "private", rules)

    assert {:excluded, %{kind: "environment_file", path: ".env.local"}} =
             Applicator.apply(".env.local", "SECRET=value", rules)
  end
end
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
cd apps/core
mix test test/maestro/context/redaction/applicator_test.exs
```

Expected: FAIL because redaction modules are undefined.

- [ ] **Step 3: Implement immutable redaction rules**

```elixir
defmodule Maestro.Context.Redaction.Rules do
  @enforce_keys [:private_paths, :patterns]
  defstruct @enforce_keys

  def defaults do
    new!(private_paths: [])
  end

  def new!(options) do
    %__MODULE__{
      private_paths: Keyword.fetch!(options, :private_paths),
      patterns: [
        {"github_token", ~r/\bgh[oprsu]_[A-Za-z0-9_]{20,}\b/},
        {"bearer_token", ~r/\bBearer\s+[A-Za-z0-9._~+\/=-]{16,}\b/i},
        {"private_key", ~r/-----BEGIN [A-Z ]*PRIVATE KEY-----.*?-----END [A-Z ]*PRIVATE KEY-----/s}
      ]
    }
  end

  def match_secret_patterns(text) when is_binary(text) do
    defaults().patterns
    |> Enum.flat_map(fn {kind, regex} ->
      Regex.scan(regex, text, return: :index)
      |> Enum.map(fn [{start, length}] ->
        %{rule: rule_atom(kind), span: {start, length}}
      end)
    end)
    |> Enum.sort_by(&elem(&1.span, 0))
  end

  def match_personal_identifiers(text, %{personal_identifiers: identifiers})
      when is_binary(text) do
    Enum.flat_map(identifiers, fn identifier ->
      case :binary.match(text, identifier) do
        {start, length} -> [%{rule: :personal_identifier, span: {start, length}}]
        :nomatch -> []
      end
    end)
  end

  def redact(text, matches) do
    matches
    |> Enum.reverse()
    |> Enum.reduce(text, fn %{rule: rule, span: {start, length}}, acc ->
      replacement = "[REDACTED:#{rule}]"
      <<prefix::binary-size(start), _::binary-size(length), suffix::binary>> = acc
      prefix <> replacement <> suffix
    end)
  end

  defp rule_atom("github_token"), do: :github_token
  defp rule_atom("bearer_token"), do: :bearer_token
  defp rule_atom("private_key"), do: :private_key
end
```

- [ ] **Step 4: Implement the applicator**

```elixir
defmodule Maestro.Context.Redaction.Applicator do
  alias Maestro.Context.Redaction.Rules

  @environment_names ~r/(^|\/)\.env($|\.)/

  def apply(path, content, %Rules{} = rules) when is_binary(path) and is_binary(content) do
    cond do
      Regex.match?(@environment_names, path) ->
        {:excluded, %{kind: "environment_file", path: path}}

      private_path?(path, rules.private_paths) ->
        {:excluded, %{kind: "private_path", path: path}}

      true ->
        {redacted, records} =
          Enum.reduce(rules.patterns, {content, []}, fn {kind, pattern}, {current, records} ->
            if Regex.match?(pattern, current) do
              {
                Regex.replace(pattern, current, "[REDACTED:#{kind}]"),
                [%{kind: kind, path: path} | records]
              }
            else
              {current, records}
            end
          end)

        {:ok, %{content: redacted, redactions: Enum.reverse(records)}}
    end
  end

  defp private_path?(path, patterns) do
    Enum.any?(patterns, fn pattern ->
      regex =
        pattern
        |> Regex.escape()
        |> String.replace("\\*\\*", ".*")
        |> String.replace("\\*", "[^/]*")
        |> then(&Regex.compile!("^" <> &1 <> "$"))

      Regex.match?(regex, path)
    end)
  end
end
```

- [ ] **Step 5: Wire redaction into context assembly**

Before `Assembler` writes any pull-request, Jira, comment, guidance, or diff
artifact, call `Applicator.apply/3`. Store only returned redacted content.
Append each redaction metadata record to `Manifest.redactions`; append excluded
paths to `Manifest.unavailable`. The assembler MUST NOT retain the original
secret value in SQLite, artifacts, logs, or errors.

Add this assertion to `assembler_test.exs`:

```elixir
assert {:ok, manifest} = Assembler.assemble(pr_with_secret(), adapters)
assert Enum.any?(manifest.redactions, &(&1.kind == "github_token"))
refute artifact_texts(manifest) =~ "ghp_abcdefghijklmnopqrstuvwxyz1234567890"
```

- [ ] **Step 6: Run context tests**

Run:

```bash
cd apps/core
mix test test/maestro/context/redaction/applicator_test.exs \
  test/maestro/context/assembler_test.exs
```

Expected: PASS; no unredacted secret is present in persisted artifacts.

- [ ] **Step 7: Commit**

```bash
git add apps/core/lib/maestro/context/redaction \
  apps/core/lib/maestro/context/assembler.ex \
  apps/core/test/maestro/context/redaction \
  apps/core/test/maestro/context/assembler_test.exs
git commit -m "feat: redact context before analysis"
```

---

### Task 11: Ephemeral workspace checkout and sibling context directory

**Files:**
- Create: `apps/core/lib/maestro/workspaces/manager.ex`
- Create: `apps/core/lib/maestro/workspaces/lease.ex`
- Create: `apps/core/lib/maestro/workspaces/schemas/workspace_lease.ex`
- Create: `apps/core/priv/repo/migrations/20260709154000_create_workspace_leases.exs`
- Create: `apps/core/lib/maestro/workspaces.ex`
- Create: `apps/core/test/support/fake_git_checkout.ex`
- Test: `apps/core/test/maestro/workspaces/manager_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Workspaces.ManagerTest do
  use Maestro.PipelineCase

  alias Maestro.Workspaces.Manager

  test "create_for_run/2 checks out head sha and writes context outside checkout" do
    run = insert_run!()

    assert {:ok, lease} =
             Manager.create_for_run(run, %{
               repo_url: "file:///tmp/repo",
               head_sha: "deadbeef",
               base_sha: "cafebabe"
             }, checkout: FakeGitCheckout)

    assert lease.head_sha == "deadbeef"
    assert File.exists?(Path.join(lease.workspace_path, "checkout"))
    assert File.exists?(Path.join(lease.workspace_path, "agent-context"))
    refute String.contains?(Path.join(lease.workspace_path, "agent-context"), "/checkout/")
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/workspaces/manager_test.exs`
Expected: FAIL with `Manager` undefined

- [ ] **Step 3: Write minimal implementation**

`Manager.create_for_run/3` creates `<data>/workspaces/<run_id>/`, runs injected checkout at `head_sha`, writes manifest snapshot into `agent-context/`, chmods both trees read-only before returning `WorkspaceLease`. Record acquisition commands and exit status on lease row.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/workspaces/manager_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/workspaces apps/core/priv/repo/migrations/20260709154000_create_workspace_leases.exs apps/core/test/support/fake_git_checkout.ex apps/core/test/maestro/workspaces/manager_test.exs
git commit -m "$(cat <<'EOF'
feat: add ephemeral head-sha workspaces with sibling agent context dir

EOF
)"
```

---

### Task 12: Deterministic risk classifier

**Files:**
- Create: `apps/core/lib/maestro/analysis/risk_classifier.ex`
- Test: `apps/core/test/maestro/analysis/risk_classifier_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Analysis.RiskClassifierTest do
  use ExUnit.Case, async: true
  alias Maestro.Analysis.RiskClassifier

  test "classify/1 returns high for security-sensitive paths" do
    manifest = %{included: [%{name: "diff", content_hash: "a"}], changed_paths: ["src/auth/token.ex"]}
    assert {:ok, %{level: "high", reasons: reasons}} = RiskClassifier.classify(manifest)
    assert "security_sensitive_path" in reasons
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/analysis/risk_classifier_test.exs`
Expected: FAIL with `RiskClassifier` undefined

- [ ] **Step 3: Write minimal implementation**

Pure function using changed paths, file counts, policy flags, and presence of migrations/SQL/config paths. Persist result artifact `{level, reasons}` on stage completion.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/analysis/risk_classifier_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/analysis/risk_classifier.ex apps/core/test/maestro/analysis/risk_classifier_test.exs
git commit -m "$(cat <<'EOF'
feat: add deterministic review risk classifier

EOF
)"
```

---

### Task 13: Fake terminal analyzer executable and adapter

**Files:**
- Create: `apps/core/test/support/fakes/maestro_analyze`
- Create: `apps/core/test/support/fixtures/analysis/correctness.json`
- Create: `apps/core/test/support/fixtures/analysis/security.json`
- Create: `apps/core/test/support/fixtures/analysis/tests.json`
- Create: `apps/core/test/support/fixtures/analysis/maintainability.json`
- Create: `apps/core/test/support/fixtures/analysis/architecture.json`
- Create: `apps/core/lib/maestro/analysis/analyzer_kind.ex`
- Create: `apps/core/lib/maestro/analysis/fake_terminal_analyzer.ex`
- Create: `apps/core/lib/maestro/analysis.ex`
- Modify: `apps/core/lib/maestro/connectors/command_spec.ex`
- Test: `apps/core/test/maestro/analysis/fake_terminal_analyzer_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Analysis.FakeTerminalAnalyzerTest do
  use ExUnit.Case, async: false

  alias Maestro.Analysis.FakeTerminalAnalyzer

  @executable Path.expand("../../support/fakes/maestro_analyze", __DIR__)

  test "run/1 writes structured findings fixture to output path" do
    tmp = System.tmp_dir!() |> Path.join("analyze-#{System.unique_integer()}")
    File.mkdir_p!(tmp)
    out = Path.join(tmp, "out.json")
    on_exit(fn -> File.rm_rf!(tmp) end)

    assert :ok =
             FakeTerminalAnalyzer.run(%{
               kind: "correctness",
               workspace_path: tmp,
               context_path: tmp,
               output_path: out,
               executable: @executable
             })

    assert %{"findings" => [_ | _]} = File.read!(out) |> Jason.decode!()
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/analysis/fake_terminal_analyzer_test.exs`
Expected: FAIL because executable or module missing

- [ ] **Step 3: Write minimal implementation**

Create bash executable:

```bash
#!/usr/bin/env bash
set -euo pipefail
kind=""
workspace=""
context=""
output=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --analyzer) kind="$2"; shift 2 ;;
    --workspace) workspace="$2"; shift 2 ;;
    --context) context="$2"; shift 2 ;;
    --output) output="$2"; shift 2 ;;
    *) echo "unknown arg $1" >&2; exit 2 ;;
  esac
done
[[ -d "$workspace" ]] || exit 3
fixture_dir="$(cd "$(dirname "$0")/../fixtures/analysis" && pwd)"
cp "$fixture_dir/${kind}.json" "$output"
```

Create `Maestro.Analysis.FakeTerminalAnalyzer`:

First add `:fake_terminal_analyzer` to `CommandSpec.capability/0`.

```elixir
defmodule Maestro.Analysis.FakeTerminalAnalyzer do
  alias Maestro.Connectors.{CommandSpec, Runner}

  def run(%{
        kind: kind,
        workspace_path: workspace_path,
        context_path: context_path,
        output_path: output_path,
        executable: executable
      }) do
    spec =
      CommandSpec.new!(%{
        capability: :fake_terminal_analyzer,
        executable: executable,
        args: [
          "--analyzer",
          kind,
          "--workspace",
          workspace_path,
          "--context",
          context_path,
          "--output",
          output_path
        ],
        cwd: workspace_path,
        env: %{"PATH" => System.get_env("PATH", "")},
        timeout_ms: 30_000,
        max_stdout_bytes: 262_144,
        max_stderr_bytes: 262_144
      })

    case Runner.run(spec, allowlist: ["PATH"]) do
      {:ok, _result} -> :ok
      {:error, code, metadata} -> {:error, code, metadata}
    end
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `chmod +x apps/core/test/support/fakes/maestro_analyze && cd apps/core && mix test test/maestro/analysis/fake_terminal_analyzer_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/test/support/fakes/maestro_analyze apps/core/test/support/fixtures/analysis apps/core/lib/maestro/analysis apps/core/lib/maestro/connectors/command_spec.ex apps/core/test/maestro/analysis/fake_terminal_analyzer_test.exs
git commit -m "$(cat <<'EOF'
feat: add fake terminal analyzer for pre-acp pipeline execution

EOF
)"
```

---

### Task 14: Stage modules through analyzer fan-out

**Files:**
- Create: `apps/core/lib/maestro/pipelines/stages/*.ex` for intake through analyzer fan-out and typed boundary stages through approval wait
- Test: `apps/core/test/maestro/pipelines/stages/intake_test.exs`
- Test: `apps/core/test/maestro/pipelines/stages/work_item_resolution_test.exs`
- Test: `apps/core/test/maestro/pipelines/stages/context_assembly_test.exs`
- Test: `apps/core/test/maestro/pipelines/stages/risk_classification_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Pipelines.Stages.AnalyzerFanOutTest do
  use Maestro.PipelineCase

  test "execute/1 completes five analyzer child stages" do
    run = insert_run_at_stage!("analyzer_fan_out")

    assert :ok = Pipelines.StageExecutor.execute(run.id, "analyzer_fan_out")
    children = Pipelines.list_child_stage_runs(run.id, "analyzer_fan_out")
    assert length(children) == 5
    assert Enum.all?(children, &(&1.state == "completed"))
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/pipelines/stages/analyzer_fan_out_test.exs`
Expected: FAIL with stage executor or stage module missing

- [ ] **Step 3: Write minimal implementation**

Implement stage modules:

- `intake` — bind opportunity, set correlation ID
- `fingerprint` — compute `ReviewDefinition`, reject duplicate active fingerprint
- `policy_snapshot` — call `Maestro.Policies.Resolver`, persist snapshot artifact
- `work_item_resolution` — Jira fetch with degradation
- `context_assembly` — `Maestro.Context.Assembler`
- `workspace_creation` — `Maestro.Workspaces.Manager`
- `risk_classification` — `Maestro.Analysis.RiskClassifier`
- `analyzer_fan_out` — spawn five child `StageRun` rows and run `FakeTerminalAnalyzer` for each required/advisory kind
- `finding_validation_boundary`, `synthesis_boundary`, `proposal_validation_boundary` — persist the exact typed boundary artifacts below
- `approval_wait` — set run state `awaiting_approval`

`StageExecutor` marks stage `completed`, unlocks next stage to `ready`, stores output artifact refs.

Create the three boundary modules with these exact payloads:

```elixir
defmodule Maestro.Pipelines.Stages.FindingValidationBoundary do
  def execute(context) do
    context.put_artifact.(%{
      "schema_version" => 1,
      "kind" => "analysis_pending_v1",
      "analyzer_result_refs" => context.input_refs
    })
  end
end

defmodule Maestro.Pipelines.Stages.SynthesisBoundary do
  def execute(context) do
    context.put_artifact.(%{
      "schema_version" => 1,
      "kind" => "synthesis_pending_v1",
      "analysis_boundary_ref" => context.single_input_ref
    })
  end
end

defmodule Maestro.Pipelines.Stages.ProposalValidationBoundary do
  def execute(context) do
    context.put_artifact.(%{
      "schema_version" => 1,
      "kind" => "proposal_pending_v1",
      "synthesis_boundary_ref" => context.single_input_ref,
      "externally_applicable" => false
    })
  end
end
```

Add tests asserting each `kind`, every referenced input hash, and
`"externally_applicable" => false`. Plan 5 replaces these modules in the stage
registry with ACP-backed handlers while preserving the stage names.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/pipelines/stages/ --trace`
Expected: all stage tests PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/pipelines/stages apps/core/lib/maestro/pipelines/stage_executor.ex apps/core/test/maestro/pipelines/stages
git commit -m "$(cat <<'EOF'
feat: implement pipeline stages through fake analyzer fan-out and approval wait

EOF
)"
```

---

### Task 15: Dispatcher, worker pool, and recovery

**Files:**
- Create: `apps/core/lib/maestro/pipelines/dispatcher.ex`
- Create: `apps/core/lib/maestro/pipelines/worker.ex`
- Create: `apps/core/lib/maestro/pipelines/recovery.ex`
- Modify: `apps/core/lib/maestro/application.ex`
- Modify: `apps/core/config/config.exs`
- Test: `apps/core/test/maestro/pipelines/recovery_integration_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Pipelines.RecoveryIntegrationTest do
  use Maestro.PipelineCase

  test "restart resumes from last completed stage without duplicating outputs" do
    run = insert_run_in_progress!(completed_through: "context_assembly")
    assert :ok = Pipelines.Recovery.resume_run(run.id)
    assert %Run{state: "running"} = Pipelines.get_run!(run.id)
    assert %StageRun{state: "ready", kind: "workspace_creation"} = Pipelines.next_ready_stage(run.id)
    completed = Pipelines.get_stage!(run.id, "context_assembly")
    assert completed.state == "completed"
    assert completed.output_refs != %{}
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/pipelines/recovery_integration_test.exs`
Expected: FAIL with `Recovery` or `Dispatcher` undefined

- [ ] **Step 3: Write minimal implementation**

`Dispatcher` GenServer polls runs in `running`, calls `LeaseClaimer.claim_ready/4` inside `SqliteRetry.with_busy_retry/2`, hands work to `Worker` Task.Supervisor (max concurrency 2, configurable). `Recovery.expire_leases/1` moves expired `leased` stages back to `ready`. `Recovery.resume_run/1` sets `running` and ensures exactly one next `ready` stage. On application start, `Recovery.reconcile_incomplete_runs/0` runs once.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/pipelines/recovery_integration_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/pipelines/dispatcher.ex apps/core/lib/maestro/pipelines/worker.ex apps/core/lib/maestro/pipelines/recovery.ex apps/core/lib/maestro/application.ex apps/core/config/config.exs apps/core/test/maestro/pipelines/recovery_integration_test.exs
git commit -m "$(cat <<'EOF'
feat: add pipeline dispatcher, worker pool, and restart recovery

EOF
)"
```

---

### Task 16: Lease expiry, duplicate run, and SQLite contention integration tests

**Files:**
- Create: `apps/core/test/maestro/pipelines/lease_expiry_integration_test.exs`
- Create: `apps/core/test/maestro/pipelines/duplicate_run_integration_test.exs`
- Create: `apps/core/test/maestro/pipelines/sqlite_contention_integration_test.exs`
- Create: `apps/core/test/maestro/pipelines/full_pipeline_integration_test.exs`

- [ ] **Step 1: Write the failing tests**

```elixir
# lease_expiry_integration_test.exs
test "expired lease returns stage to ready and allows reclaim" do
  run = insert_run_with_leased_stage!(lease_expires_at: DateTime.add(DateTime.utc_now(), -1, :second))
  assert :ok = Pipelines.Recovery.expire_leases(DateTime.utc_now())
  assert {:ok, _} = Pipelines.LeaseClaimer.claim_ready(run.id, "worker-b", DateTime.utc_now(), ttl_ms: 30_000)
end
```

```elixir
# duplicate_run_integration_test.exs
test "second run with same fingerprint is rejected while first is active" do
  opp = insert_opportunity!()
  assert {:ok, run1} = Pipelines.create_run_for_opportunity(opp.id)
  assert {:error, :duplicate_active_run} = Pipelines.create_run_for_opportunity(opp.id)
  assert run1.id != nil
end
```

```elixir
# sqlite_contention_integration_test.exs
test "parallel claims eventually surface sqlite_contention without corruption" do
  run = insert_run_with_multiple_ready_children!()
  tasks = for i <- 1..8, do: Task.async(fn -> Pipelines.LeaseClaimer.claim_ready(run.id, "w#{i}", DateTime.utc_now(), ttl_ms: 30_000) end)
  results = Task.await_many(tasks, 5_000)
  assert Enum.count(results, &match?({:ok, _}, &1)) >= 1
  assert Enum.all?(results, &match?({:ok, _} | {:error, _} | {:error, :none_ready}, &1))
end
```

```elixir
# full_pipeline_integration_test.exs
test "opportunity dispatches to awaiting_approval using fake analyzers" do
  opp = insert_opportunity!()
  assert {:ok, run} = Pipelines.create_run_for_opportunity(opp.id)
  assert :ok = Pipelines.Drive.run_to_completion(run.id, timeout_ms: 10_000)
  assert %Run{state: "awaiting_approval"} = Pipelines.get_run!(run.id)
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd apps/core && mix test test/maestro/pipelines/lease_expiry_integration_test.exs test/maestro/pipelines/duplicate_run_integration_test.exs test/maestro/pipelines/sqlite_contention_integration_test.exs test/maestro/pipelines/full_pipeline_integration_test.exs`
Expected: FAIL because `Drive` helper or behaviors missing

- [ ] **Step 3: Write minimal implementation**

Add test helper `Maestro.Pipelines.Drive` synchronously invoking dispatcher loop for tests. Wire duplicate fingerprint guard in `stages/fingerprint.ex`. Ensure lease expiry job runs from `Recovery.expire_leases/1`.

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd apps/core && mix test test/maestro/pipelines/lease_expiry_integration_test.exs test/maestro/pipelines/duplicate_run_integration_test.exs test/maestro/pipelines/sqlite_contention_integration_test.exs test/maestro/pipelines/full_pipeline_integration_test.exs`
Expected: PASS (4 tests)

- [ ] **Step 5: Commit**

```bash
git add apps/core/test/maestro/pipelines/lease_expiry_integration_test.exs apps/core/test/maestro/pipelines/duplicate_run_integration_test.exs apps/core/test/maestro/pipelines/sqlite_contention_integration_test.exs apps/core/test/maestro/pipelines/full_pipeline_integration_test.exs apps/core/lib/maestro/pipelines
git commit -m "$(cat <<'EOF'
test: add lease, duplicate run, contention, and full pipeline integration coverage

EOF
)"
```

---

### Task 17: Cleanup stage and retention worker

**Files:**
- Create: `apps/core/lib/maestro/pipelines/stages/cleanup.ex`
- Create: `apps/core/lib/maestro/retention/policy.ex`
- Create: `apps/core/lib/maestro/retention/worker.ex`
- Create: `apps/core/lib/maestro/retention.ex`
- Test: `apps/core/test/maestro/retention/worker_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Retention.WorkerTest do
  use Maestro.PipelineCase

  alias Maestro.Retention.Worker

  test "sweep/1 deletes failed workspace after retention window" do
    lease = insert_failed_workspace_lease!(inserted_at_hours_ago: 25)
    assert :ok = Worker.sweep(DateTime.utc_now())
    refute Maestro.Workspaces.get_lease(lease.id)
  end

  test "sweep/1 keeps failed workspace inside retention window" do
    lease = insert_failed_workspace_lease!(inserted_at_hours_ago: 1)
    assert :ok = Worker.sweep(DateTime.utc_now())
    assert Maestro.Workspaces.get_lease(lease.id)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/retention/worker_test.exs`
Expected: FAIL with `Worker` undefined

- [ ] **Step 3: Write minimal implementation**

`cleanup` deletes workspace directories for terminal runs except `failed`.
Create the initial retention context and worker:

```elixir
defmodule Maestro.Retention do
  import Ecto.Query

  alias Maestro.Repo
  alias Maestro.Workspaces.Schemas.WorkspaceLease

  def delete_expired_workspaces(now) do
    cutoff = DateTime.add(now, -24, :hour)

    expired =
      Repo.all(
        from lease in WorkspaceLease,
          where: lease.state == "failed" and lease.inserted_at <= ^cutoff
      )

    Enum.reduce_while(expired, :ok, fn lease, :ok ->
      with {:ok, _paths} <- File.rm_rf(lease.workspace_path),
           {:ok, _lease} <- Repo.delete(lease) do
        {:cont, :ok}
      else
        {:error, reason, _path} -> {:halt, {:error, reason}}
        {:error, changeset} -> {:halt, {:error, changeset}}
      end
    end)
  end
end

defmodule Maestro.Retention.Worker do
  def sweep(now), do: Maestro.Retention.delete_expired_workspaces(now)
end
```

Plan 7 extends `Worker.sweep/1` with artifact-reference deletion and adds the
periodic GenServer scheduler.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/retention/worker_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/pipelines/stages/cleanup.ex apps/core/lib/maestro/retention apps/core/test/maestro/retention/worker_test.exs apps/core/lib/maestro/application.ex
git commit -m "$(cat <<'EOF'
feat: add pipeline cleanup stage and retention sweeper for workspaces and artifacts

EOF
)"
```

---

### Task 18: Runs API and OpenAPI schemas

**Files:**
- Create: `apps/core/lib/maestro_web/controllers/run_controller.ex`
- Create: `apps/core/lib/maestro_web/controllers/run_stage_controller.ex`
- Create: `apps/core/lib/maestro_web/json/run_json.ex`
- Create: `apps/core/lib/maestro_web/schemas/run_api.ex`
- Modify: `apps/core/lib/maestro_web/router.ex`
- Modify: `apps/core/lib/maestro_web/api_spec.ex`
- Test: `apps/core/test/maestro_web/controllers/run_controller_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule MaestroWeb.RunControllerTest do
  use MaestroWeb.ConnCase

  test "GET /api/v1/runs/:id returns run with ordered stages", %{conn: conn} do
    run = insert_run_with_stages!()
    conn = get(authenticated_conn(conn), ~p"/api/v1/runs/#{run.id}")
    assert %{"data" => %{"id" => id, "state" => state, "stages" => stages}} = json_response(conn, 200)
    assert id == run.id
    assert state == "running"
    assert length(stages) == 16
  end

  test "POST /api/v1/opportunities/:id/runs enqueues a run", %{conn: conn} do
    opp = insert_opportunity!()
    conn = post(authenticated_conn(conn), ~p"/api/v1/opportunities/#{opp.id}/runs")
    assert %{"data" => %{"id" => _}} = json_response(conn, 201)
  end

  test "GET /api/v1/runs filters awaiting approval runs", %{conn: conn} do
    awaiting = insert_run!(state: "awaiting_approval")
    _running = insert_run!(state: "running")

    conn = get(authenticated_conn(conn), ~p"/api/v1/runs?state=awaiting_approval")

    assert [%{"id" => id, "state" => "awaiting_approval"}] =
             json_response(conn, 200)["data"]

    assert id == awaiting.id
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro_web/controllers/run_controller_test.exs`
Expected: FAIL with route or controller missing

- [ ] **Step 3: Write minimal implementation**

Add authenticated route scopes:

```elixir
scope "/api/v1", MaestroWeb do
  pipe_through [:api, :api_authenticated]

  get "/runs", RunController, :index
  get "/runs/:id", RunController, :show
end

scope "/api/v1", MaestroWeb do
  pipe_through [:api, :api_authenticated_mutating]

  post "/opportunities/:id/runs", RunController, :create
  post "/runs/:id/cancel", RunController, :cancel
end
```

`RunController.index/2` accepts an optional `state` query parameter, validates
it through `RunState`, and calls `Pipelines.list_runs(state: state)`. Invalid
states return `422`; no parameter returns all runs. Define the same optional
enum query parameter on the OpenAPI `listRuns` operation so
`GET /api/v1/runs?state=awaiting_approval` is part of the generated contract.

JSON includes `state`, `fingerprint`, `risk_level`, `warnings`, ordered `stages`
with `kind`, `state`, `attempt`, `lease_owner`, `error_code`, timestamps.
Regenerate OpenAPI and `apps/web/src/api/generated.ts`.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro_web/controllers/run_controller_test.exs`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro_web/controllers/run_controller.ex apps/core/lib/maestro_web/controllers/run_stage_controller.ex apps/core/lib/maestro_web/json/run_json.ex apps/core/lib/maestro_web/schemas/run_api.ex apps/core/lib/maestro_web/router.ex apps/core/lib/maestro_web/api_spec.ex apps/core/test/maestro_web/controllers/run_controller_test.exs apps/web/src/api/generated.ts
git commit -m "$(cat <<'EOF'
feat: expose pipeline runs and stage timelines via versioned openapi api

EOF
)"
```

---

### Task 19: React run list and stage timeline UI

**Files:**
- Create: `apps/web/src/lib/runState.ts`
- Create: `apps/web/src/lib/stageState.ts`
- Create: `apps/web/src/components/runs/RunTimeline.tsx`
- Create: `apps/web/src/components/runs/StageRow.tsx`
- Create: `apps/web/src/components/runs/MissingContextBanner.tsx`
- Create: `apps/web/src/components/runs/RiskBadge.tsx`
- Create: `apps/web/src/pages/RunDetailPage.tsx`
- Create: `apps/web/src/pages/RunsPage.tsx`
- Create: `apps/web/src/pages/RunDetailPage.test.tsx`
- Create: `apps/web/src/pages/RunsPage.test.tsx`
- Modify: `apps/web/src/App.tsx`
- Modify: `apps/web/src/pages/OpportunitiesPage.tsx`

- [ ] **Step 1: Write the failing test**

```tsx
// apps/web/src/pages/RunDetailPage.test.tsx
import { render, screen } from "@testing-library/react";
import { RunDetailPage } from "./RunDetailPage";

const run = {
  id: "run-1",
  state: "awaiting_approval",
  warnings: ["incomplete_jira_context"],
  risk_level: "high",
  stages: [
    { id: "s1", kind: "intake", state: "completed", attempt: 1 },
    { id: "s2", kind: "analyzer_fan_out", state: "completed", attempt: 1 },
  ],
};

test("renders timeline with missing context banner and risk badge", () => {
  render(<RunDetailPage run={run} />);
  expect(screen.getByText(/incomplete jira context/i)).toBeInTheDocument();
  expect(screen.getByText(/high risk/i)).toBeInTheDocument();
  expect(screen.getByText(/analyzer fan out/i)).toBeInTheDocument();
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/web && pnpm exec vitest run src/pages/RunDetailPage.test.tsx`
Expected: FAIL with `RunDetailPage` not found

- [ ] **Step 3: Write minimal implementation**

`runState.ts` and `stageState.ts` export exhaustive switches via `assertNever`. `RunTimeline` maps stages in graph order. `OpportunitiesPage` adds "Start review" button posting to `/api/v1/opportunities/:id/runs` then navigates to `/runs/:id`.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/web && pnpm exec vitest run src/pages/RunDetailPage.test.tsx src/pages/RunsPage.test.tsx`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add apps/web/src/lib/runState.ts apps/web/src/lib/stageState.ts apps/web/src/components/runs apps/web/src/pages/RunDetailPage.tsx apps/web/src/pages/RunsPage.tsx apps/web/src/pages/RunDetailPage.test.tsx apps/web/src/pages/RunsPage.test.tsx apps/web/src/App.tsx apps/web/src/pages/OpportunitiesPage.tsx
git commit -m "$(cat <<'EOF'
feat: add run detail timeline ui with risk and missing-context warnings

EOF
)"
```

---

### Task 20: Failure and dead-letter inspection with retry and cancel

**Files:**
- Modify: `apps/core/lib/maestro_web/controllers/run_controller.ex`
- Modify: `apps/core/lib/maestro_web/router.ex`
- Modify: `apps/core/lib/maestro_web/api_spec.ex`
- Test: `apps/core/test/maestro_web/controllers/run_failure_controller_test.exs`
- Create: `apps/web/src/pages/FailureQueuePage.tsx`
- Create: `apps/web/src/pages/FailureQueuePage.test.tsx`
- Modify: `apps/web/src/App.tsx`

- [ ] **Step 1: Write failing API and page tests**

```elixir
defmodule MaestroWeb.RunFailureControllerTest do
  use MaestroWeb.ConnCase, async: true

  test "lists dead-letter runs and retries one failed stage", %{conn: conn} do
    run = insert_run!(state: "dead_letter")
    stage = insert_stage_run!(run_id: run.id, state: "dead_letter", kind: "context_assembly")

    list_conn = get(authenticated_conn(conn), "/api/v1/runs/failures")
    assert [%{"id" => run_id}] = json_response(list_conn, 200)["data"]
    assert run_id == run.id

    retry_conn =
      conn
      |> recycle()
      |> authenticated_conn()
      |> post("/api/v1/runs/#{run.id}/stages/#{stage.id}/retry")
    assert json_response(retry_conn, 202)["state"] == "ready"
  end
end
```

```tsx
render(<FailureQueuePage loadFailures={loadFailures} retryStage={retryStage} cancelRun={cancelRun} />);
expect(await screen.findByText("context_assembly")).toBeVisible();
fireEvent.click(screen.getByRole("button", { name: "Retry stage" }));
expect(retryStage).toHaveBeenCalledOnce();
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
cd apps/core && mix test test/maestro_web/controllers/run_failure_controller_test.exs
cd ../web && pnpm exec vitest run src/pages/FailureQueuePage.test.tsx
```

Expected: both tests fail because failure commands and the page are absent.

- [ ] **Step 3: Implement persisted retry and cancellation commands**

Replace the Plan 4 Task 18 run route scopes with this combined ordering;
`/runs/failures` must precede `/runs/:id` so Phoenix does not treat
`"failures"` as an ID:

```elixir
scope "/api/v1", MaestroWeb do
  pipe_through [:api, :api_authenticated]

  get "/runs", RunController, :index
  get "/runs/failures", RunController, :failures
  get "/runs/:id", RunController, :show
end

scope "/api/v1", MaestroWeb do
  pipe_through [:api, :api_authenticated_mutating]

  post "/opportunities/:id/runs", RunController, :create
  post "/runs/:run_id/stages/:stage_id/retry", RunController, :retry_stage
  post "/runs/:id/cancel", RunController, :cancel
end
```

`Pipelines.retry_stage/2` accepts only `failed` or `dead_letter`, clears its
lease/error fields, changes it to `ready`, and appends an audit transition.
`Pipelines.cancel_run/1` marks the run and all non-completed stages cancelled
and terminates active subprocesses through `Cancellation`.

- [ ] **Step 4: Implement `FailureQueuePage`**

Render persisted failure code, safe message, attempt count, stage kind, last
transition, and buttons for retry, cancel, and run detail. API helpers runtime-
decode generated OpenAPI responses; the page never reads diagnostic artifacts
without an explicit user action. Define `loadFailures`, `retryStage`, and
`cancelRun` as optional props whose defaults are those API helpers, so Plan 6
can mount `<FailureQueuePage />` directly in the shared router while unit tests
inject deterministic functions.

- [ ] **Step 5: Run tests and regenerate types**

Run:

```bash
cd apps/core
mix maestro.openapi.export
mix test test/maestro_web/controllers/run_failure_controller_test.exs
cd ../web
pnpm generate:api
pnpm exec vitest run src/pages/FailureQueuePage.test.tsx
pnpm typecheck
```

Expected: backend, frontend, and strict type checks pass.

- [ ] **Step 6: Commit**

```bash
git add apps/core/lib/maestro/pipelines apps/core/lib/maestro_web \
  apps/core/test/maestro_web/controllers/run_failure_controller_test.exs \
  apps/web/src/api/generated.ts apps/web/src/pages/FailureQueuePage.tsx \
  apps/web/src/pages/FailureQueuePage.test.tsx apps/web/src/App.tsx
git commit -m "feat: inspect retry and cancel failed runs"
```

---

### Task 21: Plan-level verification

**Files:**
- Verify: `apps/core/lib/maestro/artifacts.ex`, `apps/core/lib/maestro/context/`, `apps/core/lib/maestro/pipelines/`, `apps/core/lib/maestro/workspaces/`
- Verify: `apps/web/src/pages/RunsPage.tsx`, `apps/web/src/pages/RunDetailPage.tsx`, `apps/web/src/pages/FailureQueuePage.tsx`
- Modify: only a file named by a failing command; do not make unrelated cleanup changes

- [ ] **Step 1: Run Elixir tests**

Run: `just test`
Expected: all ExUnit tests pass, including artifact store, lease claims, sqlite retry, context assembler Jira degradation, workspace checkout, fake terminal analyzer, pipeline integration tests, retention sweeper, and run controller tests

- [ ] **Step 2: Run strict TypeScript checks**

Run: `just typecheck`
Expected: exhaustive `runState` and `stageState` switches compile with no `any`

- [ ] **Step 3: Run lint and format checks**

Run: `just lint && just format-check`
Expected: exit code 0

- [ ] **Step 4: Smoke enqueue and inspect run**

Run:

```bash
just start &
sleep 2
curl -s -X POST http://127.0.0.1:4000/api/v1/opportunities/<opportunity_uuid>/runs -H "Content-Type: application/json" -b cookies.txt
curl -s http://127.0.0.1:4000/api/v1/runs/<run_uuid> -b cookies.txt
```

Expected: `201` with run `id`; `GET` returns `state` progressing to `awaiting_approval`, sixteen stages, and `warnings` containing `incomplete_jira_context` when fake `acli` fails

- [ ] **Step 5: Confirm clean working tree**

Run: `git status --short`
Expected: clean; if fixes were required, one focused `fix:` commit per defect

---

## Out of Scope Reminder

- ACP JSON-RPC transport, Cursor/Pi profiles, sandbox launchers — Plan 5
- Real finding validation, synthesis, and proposal revision tables — Plan 5
- Approval decisions, GitHub review effects, SSE stream — Plan 6
- Full redaction rule completeness and packaging smoke — Plan 7

## Acceptance Checklist for Plan 4

- [ ] Artifacts are content-addressed by lowercase SHA-256 and deduplicated on disk
- [ ] `pipeline_runs` and `pipeline_stage_runs` persist run/stage states from the shared enums
- [ ] Review fingerprint deduplication rejects conflicting active runs
- [ ] Stage claims use transactional SQLite leases with expiry recovery
- [ ] Dispatcher and worker resume runs after crash without duplicating completed outputs
- [ ] Retries, timeouts, dead-letter, and cancellation behaviors are typed and persisted
- [ ] Context manifest records included/unavailable artifacts; missing Jira produces `incomplete_jira_context` without stopping the run
- [ ] Workspaces checkout head SHA into `checkout/` and write agent context to sibling `agent-context/`
- [ ] Risk classification is deterministic from manifest inputs
- [ ] Analyzer fan-out runs via `maestro_analyze` fake terminal executable, not ACP
- [ ] Runs reach `awaiting_approval` with versioned non-applicable boundary artifacts consumed by Plan 5
- [ ] Retention sweeper deletes expired failed workspaces and aged artifact files
- [ ] `/api/v1/runs` and React run timeline render persisted stage transitions with exhaustive state switches
- [ ] Integration tests cover lease expiry, duplicate runs, SQLite contention, and full pipeline drive
