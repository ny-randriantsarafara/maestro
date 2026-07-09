# Approval, Effects, and Follow-Up Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Complete the human-controlled approval loop by persisting proposal revisions and decisions, applying exactly one validated GitHub review effect through the Effect Manager, recording hash-chained audit history, streaming persisted-state updates to React, and detecting follow-up pull request activity.

**Architecture:** Extend `Maestro.Reviews`, `Maestro.Effects`, `Maestro.Audit`, and `Maestro.FollowUp` as the only mutation and audit boundaries. Proposal edits append immutable revisions with optimistic concurrency. Decisions capture partial approval, explicit `comment`/`approve`/`request_changes` review state, and local approver identity. `Maestro.Effects.Manager` is the sole caller of `GhReviewEffectConnector`; controllers and React never invoke GitHub. Persisted SSE events reference SQLite rows written before broadcast. Follow-up scans diff stored conversation state against `GhSourceControlConnector` reads.

**Tech Stack:** Elixir, Phoenix, Ecto SQLite, ExUnit, React, strict TypeScript, Vite, Vitest, Testing Library, OpenAPI, server-sent events, `gh` CLI JSON output, fake executable fixtures on `PATH`.

## Documentation and Artifact Disposition

- **Temporary artifacts:** `docs/superpowers/plans/2026-07-09-approval-effects-follow-up.md`
- **Promote if validated:** update `docs/superpowers/specs/2026-07-09-ai-review-platform-mvp-design.md` only if implementation discovers a spec mismatch; add durable operator notes to `README.md` after Plan 7 packaging
- **Delete if not durable:** none; keep this plan until Plan 7 release hardening completes

---

## Prerequisites

Plans 1 through 5 MUST be committed and green before starting this plan.

Required upstream artifacts:

- `apps/core` Phoenix app with SQLite, `Maestro.Installation`, `Maestro.Pipelines`, `Maestro.Connectors.GitHub.GhSourceControlConnector`, `Maestro.Analysis`, and synthesis stage output that creates proposal revision 1
- `apps/web` React shell with generated OpenAPI types at `apps/web/src/api/generated.ts`
- Root commands from the roadmap: `just format-check`, `just lint`, `just typecheck`, `just test`
- Pipeline stages through `approval_wait` with run state `awaiting_approval`

If any prerequisite is missing, stop and execute the earlier plan first.

## File Map

### Elixir — create or extend

- `apps/core/priv/repo/migrations/20260709260000_create_decisions_effects_and_audit.exs`
- `apps/core/lib/maestro/reviews/proposal.ex` (extend the Plan 5 schema)
- `apps/core/lib/maestro/reviews/proposal_revision.ex` (extend the Plan 5 schema)
- `apps/core/lib/maestro/reviews/proposal_comment.ex` (extend the Plan 5 schema)
- `apps/core/lib/maestro/reviews/decision.ex`
- `apps/core/lib/maestro/reviews.ex`
- `apps/core/lib/maestro/reviews/revision_editor.ex`
- `apps/core/lib/maestro/reviews/decision_recorder.ex`
- `apps/core/lib/maestro/effects/effect.ex`
- `apps/core/lib/maestro/effects/manager.ex`
- `apps/core/lib/maestro/effects/validator.ex`
- `apps/core/lib/maestro/effects/reconciler.ex`
- `apps/core/lib/maestro/effects/marker.ex`
- `apps/core/lib/maestro/audit/entry.ex`
- `apps/core/lib/maestro/audit/chain.ex`
- `apps/core/lib/maestro/audit.ex`
- `apps/core/lib/maestro/follow_up/scanner.ex`
- `apps/core/lib/maestro/follow_up/cursor.ex`
- `apps/core/lib/maestro/follow_up.ex`
- `apps/core/lib/maestro/installation/approver_identity.ex`
- `apps/core/priv/repo/migrations/20260709260050_add_approver_identity_to_installation_settings.exs`
- `apps/core/priv/repo/migrations/20260709260100_create_safety_settings.exs`
- `apps/core/priv/repo/migrations/20260709260200_create_follow_up_cursors.exs`
- `apps/core/lib/maestro/settings/emergency_stop.ex`
- `apps/core/lib/maestro/connectors/source_control_effect.ex`
- `apps/core/lib/maestro/connectors/github/gh_review_effect_connector.ex`
- `apps/core/lib/maestro/pipelines/stages/effect_validation.ex`
- `apps/core/lib/maestro/pipelines/stages/effect_application.ex`
- `apps/core/lib/maestro/pipelines/stages/follow_up_registration.ex`
- `apps/core/lib/maestro_web/controllers/proposal_controller.ex`
- `apps/core/lib/maestro_web/controllers/decision_controller.ex`
- `apps/core/lib/maestro_web/controllers/effect_controller.ex`
- `apps/core/lib/maestro_web/controllers/audit_controller.ex`
- `apps/core/lib/maestro_web/controllers/emergency_stop_controller.ex`
- `apps/core/lib/maestro_web/controllers/event_stream_controller.ex`
- `apps/core/lib/maestro_web/channels/run_events.ex`
- `apps/core/lib/maestro_web/schemas/review_api.ex`
- `apps/core/test/support/fake_gh_review_effect.ex`
- `apps/core/test/support/review_fixtures.ex`
- `apps/core/test/support/fixtures/gh/review_submit_success.json`
- `apps/core/test/support/fixtures/gh/review_submit_timeout.json`
- `apps/core/test/support/fixtures/gh/review_list_with_marker.json`
- `apps/core/test/support/fixtures/gh/pr_head_changed.json`
- `apps/core/test/support/fixtures/gh/pr_closed.json`
- `apps/core/test/support/fixtures/gh/pr_merged.json`
- `apps/core/test/support/fixtures/gh/pr_comments_replied.json`
- `apps/core/test/support/fixtures/gh/pr_checks_changed.json`
- `apps/core/test/maestro/reviews/revision_editor_test.exs`
- `apps/core/test/maestro/reviews/decision_recorder_test.exs`
- `apps/core/test/maestro/effects/manager_test.exs`
- `apps/core/test/maestro/effects/validator_test.exs`
- `apps/core/test/maestro/effects/reconciler_test.exs`
- `apps/core/test/maestro/audit/chain_test.exs`
- `apps/core/test/maestro/follow_up/scanner_test.exs`
- `apps/core/test/maestro/connectors/github/gh_review_effect_connector_test.exs`
- `apps/core/test/maestro/pipelines/effect_flow_integration_test.exs`
- `apps/core/test/maestro_web/controllers/proposal_controller_test.exs`
- `apps/core/test/maestro_web/controllers/event_stream_controller_test.exs`

### Elixir — modify

- `apps/core/lib/maestro/installation.ex`
- `apps/core/lib/maestro/pipelines.ex`
- `apps/core/lib/maestro/pipelines/run.ex`
- `apps/core/lib/maestro/application.ex`
- `apps/core/lib/maestro_web/router.ex`
- `apps/core/lib/maestro_web/api_spec.ex`
- `apps/core/test/support/conn_case.ex`
- `apps/core/mix.exs` (only if a new compile-time dependency is required; prefer existing deps from Plan 1)

### React — create

- `apps/web/src/lib/sanitizeMarkdown.ts`
- `apps/web/src/lib/sanitizeMarkdown.test.ts`
- `apps/web/src/hooks/useEventStream.ts`
- `apps/web/src/hooks/useEventStream.test.ts`
- `apps/web/src/pages/PendingApprovalPage.tsx`
- `apps/web/src/pages/PendingApprovalPage.test.tsx`
- `apps/web/src/pages/ProposalEditorPage.tsx`
- `apps/web/src/pages/ProposalEditorPage.test.tsx`
- `apps/web/src/pages/AuditHistoryPage.tsx`
- `apps/web/src/pages/AuditHistoryPage.test.tsx`
- `apps/web/src/pages/EmergencyStopPage.tsx`
- `apps/web/src/pages/EmergencyStopPage.test.tsx`
- `apps/web/src/components/proposal/RevisionDiff.tsx`
- `apps/web/src/components/proposal/CommentApprovalList.tsx`
- `apps/web/src/components/proposal/ReviewStateSelector.tsx`
- `apps/web/src/components/proposal/FinalConfirmation.tsx`
- `apps/web/src/components/audit/AuditChainTable.tsx`
- `apps/web/src/router.tsx`

### React — modify

- `apps/web/src/App.tsx`
- `apps/web/src/main.tsx`
- `apps/web/src/pages/OpportunitiesPage.tsx`
- `apps/web/src/pages/OpportunitiesPage.test.tsx`
- `apps/web/src/pages/RunDetailPage.tsx`
- `apps/web/src/pages/RunDetailPage.test.tsx`
- `apps/web/src/components/runs/RunTimeline.tsx`
- `apps/web/package.json` (add markdown sanitization libraries through `pnpm`, lockfile owns versions)
- `apps/web/src/api/generated.ts` (regenerated from OpenAPI; never hand-edit)

---

### Task 1: Review approval persistence schemas

**Files:**
- Create: `apps/core/priv/repo/migrations/20260709260000_create_decisions_effects_and_audit.exs`
- Modify: `apps/core/lib/maestro/reviews/proposal.ex`
- Modify: `apps/core/lib/maestro/reviews/proposal_revision.ex`
- Modify: `apps/core/lib/maestro/reviews/proposal_comment.ex`
- Create: `apps/core/lib/maestro/reviews/decision.ex`
- Create: `apps/core/lib/maestro/effects/effect.ex`
- Create: `apps/core/lib/maestro/audit/entry.ex`
- Create: `apps/core/test/support/review_fixtures.ex`
- Modify: `apps/core/test/support/conn_case.ex`
- Test: `apps/core/test/maestro/reviews/schema_changeset_test.exs`

- [ ] **Step 1: Write the failing schema test**

```elixir
# apps/core/test/maestro/reviews/schema_changeset_test.exs
defmodule Maestro.Reviews.SchemaChangesetTest do
  use Maestro.DataCase, async: true

  import Maestro.ReviewFixtures

  alias Maestro.Reviews.{Proposal, ProposalRevision, ProposalComment, Decision}
  alias Maestro.Effects.Effect
  alias Maestro.Audit.Entry

  test "proposal revision changeset rejects an unknown review state" do
    attrs = %{
      proposal_id: Ecto.UUID.generate(),
      revision_number: 1,
      summary: "Looks good with one nit",
      recommended_review_state: "ship_it",
      final_review_state: nil,
      content_hash: String.duplicate("a", 64)
    }

    assert {:error, changeset} =
             %ProposalRevision{}
             |> ProposalRevision.changeset(attrs)
             |> apply_action(:insert)

    assert "is invalid" in errors_on(changeset).recommended_review_state
  end

  test "decision changeset accepts explicit final review states" do
    for state <- ["comment", "approve", "request_changes"] do
      attrs = %{
        proposal_id: Ecto.UUID.generate(),
        revision_id: Ecto.UUID.generate(),
        run_id: Ecto.UUID.generate(),
        decision: "edit_and_approve",
        final_review_state: state,
        approver_identity: "maestro-install-1:jdoe",
        selected_comment_ids: Jason.encode!(["comment-1"]),
        policy_snapshot_hash: String.duplicate("b", 64)
      }

      assert {:ok, _} = Decision.changeset(%Decision{}, attrs) |> apply_action(:insert)
    end
  end

  test "effect changeset enforces lifecycle enum" do
    attrs = %{
      decision_id: Ecto.UUID.generate(),
      run_id: Ecto.UUID.generate(),
      state: "proposed",
      marker: "maestro-effect-#{Ecto.UUID.generate()}",
      idempotency_key: "effect-key-1",
      payload_hash: String.duplicate("c", 64)
    }

    assert {:ok, _} = Effect.changeset(%Effect{}, attrs) |> apply_action(:insert)
  end

  test "audit entry changeset requires previous hash for chain" do
    attrs = %{
      actor: "maestro-install-1:jdoe",
      action: "decision.recorded",
      target_type: "decision",
      target_id: Ecto.UUID.generate(),
      payload_hash: String.duplicate("d", 64),
      previous_hash: String.duplicate("0", 64),
      entry_hash: String.duplicate("e", 64)
    }

    assert {:ok, _} = Entry.changeset(%Entry{}, attrs) |> apply_action(:insert)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/reviews/schema_changeset_test.exs
```

Expected: FAIL with `module Maestro.Reviews.SchemaChangesetTest is not available` or `function changeset/2 is undefined`.

- [ ] **Step 3: Write minimal migration and schemas**

```elixir
# apps/core/priv/repo/migrations/20260709260000_create_decisions_effects_and_audit.exs
defmodule Maestro.Repo.Migrations.CreateDecisionsEffectsAndAudit do
  use Ecto.Migration

  def change do
    create table(:decisions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :proposal_id, references(:proposals, type: :binary_id, on_delete: :restrict), null: false
      add :revision_id, references(:proposal_revisions, type: :binary_id, on_delete: :restrict), null: false
      add :run_id, references(:pipeline_runs, type: :binary_id, on_delete: :restrict), null: false
      add :decision, :string, null: false
      add :final_review_state, :string
      add :approver_identity, :string, null: false
      add :selected_comment_ids, :text, null: false
      add :rationale, :text
      add :policy_snapshot_hash, :string, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create table(:effects, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :decision_id, references(:decisions, type: :binary_id, on_delete: :restrict), null: false
      add :run_id, references(:pipeline_runs, type: :binary_id, on_delete: :restrict), null: false
      add :state, :string, null: false
      add :marker, :string, null: false
      add :idempotency_key, :string, null: false
      add :payload_hash, :string, null: false
      add :external_review_id, :string
      add :error_code, :string
      add :error_message, :text
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:effects, [:idempotency_key])
    create unique_index(:effects, [:decision_id])

    create table(:audit_entries, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :actor, :string, null: false
      add :action, :string, null: false
      add :target_type, :string, null: false
      add :target_id, :binary_id, null: false
      add :run_id, references(:pipeline_runs, type: :binary_id, on_delete: :nilify_all)
      add :proposal_revision_id, references(:proposal_revisions, type: :binary_id, on_delete: :nilify_all)
      add :decision_id, references(:decisions, type: :binary_id, on_delete: :nilify_all)
      add :effect_id, references(:effects, type: :binary_id, on_delete: :nilify_all)
      add :payload_json, :text, null: false
      add :payload_hash, :string, null: false
      add :previous_hash, :string, null: false
      add :entry_hash, :string, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:audit_entries, [:entry_hash])
  end
end
```

Replace the Plan 5 schema modules with these extended definitions. The
`proposals`, `proposal_revisions`, and `proposal_comments` tables remain owned
by migration `20260709164000_create_proposal_tables.exs`; Task 1 does not create
them again.

```elixir
# apps/core/lib/maestro/reviews/proposal_revision.ex
defmodule Maestro.Reviews.ProposalRevision do
  use Ecto.Schema
  import Ecto.Changeset

  @review_states ~w(comment approve request_changes)

  @primary_key {:id, :binary_id, autogenerate: true}
  schema "proposal_revisions" do
    field :revision_number, :integer
    field :summary, :string
    field :recommended_review_state, :string
    field :final_review_state, :string
    field :content_hash, :string
    field :edited_by, :string
    belongs_to :proposal, Maestro.Reviews.Proposal, type: :binary_id
    belongs_to :parent_revision, __MODULE__, type: :binary_id
    has_many :comments, Maestro.Reviews.ProposalComment, foreign_key: :revision_id
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(revision, attrs) do
    revision
    |> cast(attrs, [:proposal_id, :revision_number, :parent_revision_id, :summary,
                      :recommended_review_state, :final_review_state, :content_hash, :edited_by])
    |> validate_required([:proposal_id, :revision_number, :summary, :recommended_review_state, :content_hash])
    |> validate_inclusion(:recommended_review_state, @review_states)
    |> validate_inclusion(:final_review_state, @review_states)
    |> unique_constraint([:proposal_id, :revision_number])
  end
end
```

Replace `apps/core/lib/maestro/reviews/proposal.ex`:

```elixir
defmodule Maestro.Reviews.Proposal do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "proposals" do
    field :pull_request_external_id, :string
    field :reviewed_head_sha, :string
    field :current_revision_number, :integer, default: 1
    belongs_to :run, Maestro.Pipelines.Run
    has_many :revisions, Maestro.Reviews.ProposalRevision
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(proposal, attrs) do
    proposal
    |> cast(attrs, [
      :run_id,
      :pull_request_external_id,
      :reviewed_head_sha,
      :current_revision_number
    ])
    |> validate_required([
      :run_id,
      :pull_request_external_id,
      :reviewed_head_sha,
      :current_revision_number
    ])
    |> validate_number(:current_revision_number, greater_than: 0)
    |> unique_constraint(:run_id)
  end
end
```

Replace `apps/core/lib/maestro/reviews/proposal_comment.ex`:

```elixir
defmodule Maestro.Reviews.ProposalComment do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "proposal_comments" do
    field :finding_id, :string
    field :path, :string
    field :line, :integer
    field :body, :string
    field :approved, :boolean, default: true
    belongs_to :revision, Maestro.Reviews.ProposalRevision
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(comment, attrs) do
    comment
    |> cast(attrs, [:revision_id, :finding_id, :path, :line, :body, :approved])
    |> validate_required([:revision_id, :body, :approved])
    |> validate_number(:line, greater_than: 0)
  end
end
```

Create `apps/core/lib/maestro/reviews/decision.ex`:

```elixir
defmodule Maestro.Reviews.Decision do
  use Ecto.Schema
  import Ecto.Changeset

  @decisions ~w(approve edit_and_approve reject request_regeneration mark_not_useful cancel_stale)
  @review_states ~w(comment approve request_changes)
  @approval_decisions ~w(approve edit_and_approve)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "decisions" do
    field :decision, :string
    field :final_review_state, :string
    field :approver_identity, :string
    field :selected_comment_ids, :string
    field :rationale, :string
    field :policy_snapshot_hash, :string
    belongs_to :proposal, Maestro.Reviews.Proposal
    belongs_to :revision, Maestro.Reviews.ProposalRevision
    belongs_to :run, Maestro.Pipelines.Run
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(decision, attrs) do
    normalized = encode_comment_ids(attrs)

    decision
    |> cast(normalized, [
      :proposal_id,
      :revision_id,
      :run_id,
      :decision,
      :final_review_state,
      :approver_identity,
      :selected_comment_ids,
      :rationale,
      :policy_snapshot_hash
    ])
    |> validate_required([
      :proposal_id,
      :revision_id,
      :run_id,
      :decision,
      :approver_identity,
      :selected_comment_ids,
      :policy_snapshot_hash
    ])
    |> validate_inclusion(:decision, @decisions)
    |> validate_review_state()
  end

  def selected_comment_ids(%__MODULE__{selected_comment_ids: encoded}) do
    Jason.decode!(encoded)
  end

  defp encode_comment_ids(attrs) do
    case Map.fetch(attrs, :selected_comment_ids) do
      {:ok, ids} when is_list(ids) -> Map.put(attrs, :selected_comment_ids, Jason.encode!(ids))
      _other -> attrs
    end
  end

  defp validate_review_state(changeset) do
    decision = get_field(changeset, :decision)

    if decision in @approval_decisions do
      changeset
      |> validate_required([:final_review_state])
      |> validate_inclusion(:final_review_state, @review_states)
    else
      changeset
    end
  end
end
```

Create `apps/core/lib/maestro/effects/effect.ex`:

```elixir
defmodule Maestro.Effects.Effect do
  use Ecto.Schema
  import Ecto.Changeset

  @states ~w(proposed validated authorized applying applied uncertain failed reconciled)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "effects" do
    field :state, :string
    field :marker, :string
    field :idempotency_key, :string
    field :payload_hash, :string
    field :external_review_id, :string
    field :error_code, :string
    field :error_message, :string
    belongs_to :decision, Maestro.Reviews.Decision
    belongs_to :run, Maestro.Pipelines.Run
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(effect, attrs) do
    effect
    |> cast(attrs, [
      :decision_id,
      :run_id,
      :state,
      :marker,
      :idempotency_key,
      :payload_hash,
      :external_review_id,
      :error_code,
      :error_message
    ])
    |> validate_required([
      :decision_id,
      :run_id,
      :state,
      :marker,
      :idempotency_key,
      :payload_hash
    ])
    |> validate_inclusion(:state, @states)
    |> unique_constraint(:decision_id)
    |> unique_constraint(:idempotency_key)
  end
end
```

Create `apps/core/lib/maestro/audit/entry.ex`:

```elixir
defmodule Maestro.Audit.Entry do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "audit_entries" do
    field :actor, :string
    field :action, :string
    field :target_type, :string
    field :target_id, :binary_id
    field :payload_json, :string
    field :payload_hash, :string
    field :previous_hash, :string
    field :entry_hash, :string
    belongs_to :run, Maestro.Pipelines.Run
    belongs_to :proposal_revision, Maestro.Reviews.ProposalRevision
    belongs_to :decision, Maestro.Reviews.Decision
    belongs_to :effect, Maestro.Effects.Effect
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(entry, attrs) do
    entry
    |> cast(attrs, [
      :actor,
      :action,
      :target_type,
      :target_id,
      :run_id,
      :proposal_revision_id,
      :decision_id,
      :effect_id,
      :payload_json,
      :payload_hash,
      :previous_hash,
      :entry_hash
    ])
    |> validate_required([
      :actor,
      :action,
      :target_type,
      :target_id,
      :payload_json,
      :payload_hash,
      :previous_hash,
      :entry_hash
    ])
    |> unique_constraint(:entry_hash)
  end
end
```

Create `apps/core/test/support/review_fixtures.ex`:

```elixir
defmodule Maestro.ReviewFixtures do
  alias Maestro.Effects.Effect
  alias Maestro.Pipelines
  alias Maestro.Repo
  alias Maestro.Reviews.{Decision, Proposal, ProposalComment, ProposalRevision}

  import Maestro.DiscoveryFixtures

  def insert_run!(attrs \\ []) do
    opportunity = opportunity_fixture()
    {:ok, run} = Pipelines.create_run_for_opportunity(opportunity.id)
    run |> Ecto.Changeset.change(Map.new(attrs)) |> Repo.update!()
  end

  def insert_proposal!(attrs \\ []) do
    attributes = Map.new(attrs)
    run = run_for(attributes)

    defaults = %{
      run_id: run.id,
      pull_request_external_id: "42",
      reviewed_head_sha: "abc123",
      current_revision_number: 1
    }

    %Proposal{}
    |> Proposal.changeset(Map.merge(defaults, attributes))
    |> Repo.insert!()
  end

  def insert_revision!(attrs \\ []) do
    attributes = Map.new(attrs)
    proposal = proposal_for(attributes)

    defaults = %{
      proposal_id: proposal.id,
      revision_number: 1,
      summary: "Review summary",
      recommended_review_state: "comment",
      final_review_state: nil,
      content_hash: String.duplicate("a", 64)
    }

    %ProposalRevision{}
    |> ProposalRevision.changeset(Map.merge(defaults, attributes))
    |> Repo.insert!()
  end

  def insert_comment!(attrs \\ []) do
    attributes = Map.new(attrs)
    revision = revision_for(attributes)

    defaults = %{revision_id: revision.id, body: "Review comment", approved: true}

    %ProposalComment{}
    |> ProposalComment.changeset(Map.merge(defaults, attributes))
    |> Repo.insert!()
  end

  def insert_decision!(attrs \\ []) do
    attributes = Map.new(attrs)
    run = run_for(attributes)
    proposal = proposal_for(Map.put_new(attributes, :run_id, run.id))
    revision = revision_for(Map.put_new(attributes, :proposal_id, proposal.id))

    defaults = %{
      run_id: run.id,
      proposal_id: proposal.id,
      revision_id: revision.id,
      decision: "approve",
      final_review_state: "comment",
      approver_identity: "install-abc:jdoe",
      selected_comment_ids: [],
      policy_snapshot_hash: String.duplicate("b", 64)
    }

    %Decision{}
    |> Decision.changeset(Map.merge(defaults, attributes))
    |> Repo.insert!()
  end

  def insert_effect!(attrs \\ []) do
    attributes = Map.new(attrs)
    decision = Map.get_lazy(attributes, :decision, &insert_decision!/0)
    run_id = Map.get(attributes, :run_id, decision.run_id)
    unique = Ecto.UUID.generate()

    defaults = %{
      decision_id: decision.id,
      run_id: run_id,
      state: "proposed",
      marker: "<!-- maestro:effect:#{unique} -->",
      idempotency_key: "github-review:#{unique}",
      payload_hash: String.duplicate("c", 64)
    }

    effect_attrs = attributes |> Map.drop([:decision]) |> then(&Map.merge(defaults, &1))
    %Effect{} |> Effect.changeset(effect_attrs) |> Repo.insert!()
  end

  def load_fixture!(name) do
    path = Path.expand("fixtures/gh/#{name}", __DIR__)
    path |> File.read!() |> Jason.decode!()
  end

  def fake_connector, do: Maestro.Test.FakeReviewEffectConnector

  defp run_for(attributes) do
    case Map.get(attributes, :run_id) do
      nil -> insert_run!()
      run_id -> Repo.get!(Maestro.Pipelines.Run, run_id)
    end
  end

  defp proposal_for(attributes) do
    case Map.get(attributes, :proposal_id) do
      nil -> insert_proposal!(Map.take(attributes, [:run_id]))
      proposal_id -> Repo.get!(Proposal, proposal_id)
    end
  end

  defp revision_for(attributes) do
    case Map.get(attributes, :revision_id) do
      nil -> insert_revision!(Map.take(attributes, [:proposal_id]))
      revision_id -> Repo.get!(ProposalRevision, revision_id)
    end
  end
end

defmodule Maestro.Test.FakeReviewEffectConnector do
  def submit_review(_request, _options), do: {:ok, %{external_review_id: "review-fixture"}}
end
```

Add `import Maestro.ReviewFixtures` inside the `using` quote in
`apps/core/test/support/conn_case.ex`. DataCase tests in this plan import the
fixtures explicitly to avoid conflicting with Plan 4's `PipelineCase` helpers.

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix ecto.migrate && mix test test/maestro/reviews/schema_changeset_test.exs
```

Expected: `3 tests, 0 failures` (or `4 tests, 0 failures` if all cases are kept).

- [ ] **Step 5: Commit**

```bash
git add apps/core/priv/repo/migrations/20260709260000_create_decisions_effects_and_audit.exs \
  apps/core/lib/maestro/reviews \
  apps/core/lib/maestro/effects/effect.ex \
  apps/core/lib/maestro/audit/entry.ex \
  apps/core/test/support/review_fixtures.ex \
  apps/core/test/support/conn_case.ex \
  apps/core/test/maestro/reviews/schema_changeset_test.exs
git commit -m "$(cat <<'EOF'
feat: add proposal, decision, effect, and audit schemas

EOF
)"
```

---

### Task 2: Local approver identity

**Files:**
- Create: `apps/core/lib/maestro/installation/approver_identity.ex`
- Create: `apps/core/priv/repo/migrations/20260709260050_add_approver_identity_to_installation_settings.exs`
- Modify: `apps/core/lib/maestro/installation.ex`
- Modify: `apps/core/lib/maestro/installation/setting.ex`
- Test: `apps/core/test/maestro/installation/approver_identity_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Installation.ApproverIdentityTest do
  use Maestro.DataCase, async: true

  alias Maestro.Installation.ApproverIdentity

  test "builds stable installation plus os username identity" do
    assert ApproverIdentity.build("install-abc", "jdoe") == "install-abc:jdoe"
  end

  test "rejects blank components" do
    assert {:error, :invalid_identity} = ApproverIdentity.validate("install-abc:")
    assert {:error, :invalid_identity} = ApproverIdentity.validate(":jdoe")
  end

  test "persists installation identity and OS username" do
    assert :ok = Maestro.Installation.ensure_ready!()
    assert {:ok, identity} = Maestro.Installation.approver_identity()
    assert :ok = ApproverIdentity.validate(identity)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/installation/approver_identity_test.exs
```

Expected: FAIL with `module Maestro.Installation.ApproverIdentity is not available`.

- [ ] **Step 3: Implement approver identity helper and installation hook**

```elixir
defmodule Maestro.Installation.ApproverIdentity do
  @moduledoc false

  def build(installation_id, os_username) do
    "#{installation_id}:#{os_username}"
  end

  def validate(value) when is_binary(value) do
    case String.split(value, ":", parts: 2) do
      [left, right] when left != "" and right != "" -> :ok
      _ -> {:error, :invalid_identity}
    end
  end
end
```

Create
`apps/core/priv/repo/migrations/20260709260050_add_approver_identity_to_installation_settings.exs`:

```elixir
defmodule Maestro.Repo.Migrations.AddApproverIdentityToInstallationSettings do
  use Ecto.Migration

  def change do
    alter table(:installation_settings) do
      add :installation_id, :string
      add :os_username, :string
    end

    create unique_index(:installation_settings, [:installation_id])
  end
end
```

Add `installation_id` and `os_username` string fields to
`Maestro.Installation.Setting`, include them in `cast/3`, and extend the Plan 1
installation context:

```elixir
def ensure_ready! do
  with {:ok, setting} <- fetch_or_create_setting(),
       {:ok, _ready} <- ensure_identity(setting) do
    :ok
  else
    {:error, changeset} ->
      raise "installation initialization failed: #{inspect(changeset.errors)}"
  end
end

def approver_identity do
  with :ok <- ensure_ready!(),
       %Setting{installation_id: installation_id, os_username: os_username} <-
         Repo.one(Setting) do
    {:ok, Maestro.Installation.ApproverIdentity.build(installation_id, os_username)}
  end
end

defp ensure_identity(%Setting{installation_id: installation_id, os_username: os_username} = setting)
     when is_binary(installation_id) and is_binary(os_username) do
  {:ok, setting}
end

defp ensure_identity(setting) do
  username =
    System.get_env("USER") ||
      System.get_env("USERNAME") ||
      raise "OS username is unavailable"

  installation_id =
    "install-" <> Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)

  setting
  |> Setting.changeset(%{installation_id: installation_id, os_username: username})
  |> Repo.update()
end
```

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/installation/approver_identity_test.exs
```

Expected: `3 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/installation.ex apps/core/lib/maestro/installation/setting.ex apps/core/lib/maestro/installation/approver_identity.ex apps/core/priv/repo/migrations/20260709260050_add_approver_identity_to_installation_settings.exs apps/core/test/maestro/installation/approver_identity_test.exs
git commit -m "$(cat <<'EOF'
feat: persist local approver identity for audit decisions

EOF
)"
```

---

### Task 3: Immutable proposal revision editor

**Files:**
- Create: `apps/core/lib/maestro/reviews/revision_editor.ex`
- Create: `apps/core/lib/maestro/reviews.ex`
- Test: `apps/core/test/maestro/reviews/revision_editor_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Reviews.RevisionEditorTest do
  use Maestro.DataCase, async: true

  import Maestro.ReviewFixtures

  alias Maestro.Reviews
  alias Maestro.Reviews.RevisionEditor

  setup do
    run = insert_run!(state: "awaiting_approval")
    proposal = insert_proposal!(run_id: run.id, current_revision_number: 1)
    revision = insert_revision!(proposal_id: proposal.id, revision_number: 1, summary: "Initial")
    insert_comment!(revision_id: revision.id, body: "nit on line 10", approved: true)
    %{run: run, proposal: proposal, revision: revision}
  end

  test "creates revision 2 without mutating revision 1", %{proposal: proposal, revision: revision} do
    assert {:ok, new_revision} =
             RevisionEditor.create_from_edit(proposal, revision.revision_number, %{
               summary: "Edited summary",
               comments: [%{id: nil, body: "nit on line 10", path: "lib/a.ex", line: 10, approved: false}],
               edited_by: "install-abc:jdoe"
             })

    assert new_revision.revision_number == 2
    assert new_revision.parent_revision_id == revision.id
    refreshed = Reviews.get_revision!(revision.id)
    assert refreshed.summary == "Initial"
  end

  test "returns stale_revision when expected number is behind current", %{proposal: proposal} do
    assert {:error, :stale_revision} =
             RevisionEditor.create_from_edit(proposal, 1, %{summary: "too late", comments: [], edited_by: "install-abc:jdoe"})
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/reviews/revision_editor_test.exs
```

Expected: FAIL with `function create_from_edit/3 is undefined`.

- [ ] **Step 3: Implement immutable revision append**

```elixir
defmodule Maestro.Reviews.RevisionEditor do
  alias Maestro.Repo
  alias Maestro.Reviews.{Proposal, ProposalRevision, ProposalComment}

  def create_from_edit(%Proposal{} = proposal, expected_revision_number, attrs) do
    if proposal.current_revision_number != expected_revision_number do
      {:error, :stale_revision}
    else
      Repo.transaction(fn ->
        next_number = proposal.current_revision_number + 1
        parent = Repo.get_by!(ProposalRevision, proposal_id: proposal.id, revision_number: expected_revision_number)

        revision_attrs =
          attrs
          |> Map.take([:summary, :edited_by])
          |> Map.put(:proposal_id, proposal.id)
          |> Map.put(:revision_number, next_number)
          |> Map.put(:parent_revision_id, parent.id)
          |> Map.put(:recommended_review_state, parent.recommended_review_state)
          |> Map.put(:content_hash, content_hash(attrs))

        {:ok, revision} =
          %ProposalRevision{}
          |> ProposalRevision.changeset(revision_attrs)
          |> Repo.insert()

        Enum.each(attrs[:comments] || [], fn comment ->
          %ProposalComment{}
          |> ProposalComment.changeset(%{
            revision_id: revision.id,
            body: comment.body,
            path: comment.path,
            line: comment.line,
            approved: comment.approved
          })
          |> Repo.insert!()
        end)

        proposal
        |> Ecto.Changeset.change(current_revision_number: next_number)
        |> Repo.update!()

        revision
      end)
    end
  end

  defp content_hash(attrs) do
    :crypto.hash(:sha256, Jason.encode!(%{summary: attrs.summary, comments: attrs[:comments] || []}))
    |> Base.encode16(case: :lower)
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/reviews/revision_editor_test.exs
```

Expected: `2 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/reviews.ex apps/core/lib/maestro/reviews/revision_editor.ex apps/core/test/maestro/reviews/revision_editor_test.exs
git commit -m "$(cat <<'EOF'
feat: append immutable proposal revisions with stale conflict detection

EOF
)"
```

---

### Task 4: Decision recorder with partial approval and regeneration

**Files:**
- Create: `apps/core/lib/maestro/reviews/decision_recorder.ex`
- Test: `apps/core/test/maestro/reviews/decision_recorder_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Reviews.DecisionRecorderTest do
  use Maestro.DataCase, async: true

  import Maestro.ReviewFixtures

  alias Maestro.Reviews.DecisionRecorder

  setup do
    run = insert_run!(state: "awaiting_approval")
    proposal = insert_proposal!(run_id: run.id, current_revision_number: 2)
    revision = insert_revision!(proposal_id: proposal.id, revision_number: 2)
    c1 = insert_comment!(revision_id: revision.id, approved: true)
    c2 = insert_comment!(revision_id: revision.id, approved: false)
    %{run: run, proposal: proposal, revision: revision, comments: [c1, c2]}
  end

  test "records partial approval with explicit final review state", %{run: run, proposal: proposal, revision: revision, comments: [c1, _c2]} do
    assert {:ok, decision} =
             DecisionRecorder.record(proposal, revision.revision_number, %{
               decision: "edit_and_approve",
               final_review_state: "request_changes",
               approver_identity: "install-abc:jdoe",
               selected_comment_ids: [c1.id],
               rationale: "Only blocker retained",
               policy_snapshot_hash: String.duplicate("f", 64)
             })

    assert decision.final_review_state == "request_changes"
    assert run |> Repo.reload!() |> Map.fetch!(:state) == "approved"
  end

  test "records rejection and moves run to rejected", %{proposal: proposal, revision: revision} do
    assert {:ok, _decision} =
             DecisionRecorder.record(proposal, revision.revision_number, %{
               decision: "reject",
               approver_identity: "install-abc:jdoe",
               selected_comment_ids: [],
               rationale: "Not actionable",
               policy_snapshot_hash: String.duplicate("f", 64)
             })

    assert Repo.get!(Maestro.Pipelines.Run, proposal.run_id).state == "rejected"
  end

  test "records regeneration request without creating an effect", %{proposal: proposal, revision: revision} do
    assert {:ok, _decision} =
             DecisionRecorder.record(proposal, revision.revision_number, %{
               decision: "request_regeneration",
               approver_identity: "install-abc:jdoe",
               selected_comment_ids: [],
               policy_snapshot_hash: String.duplicate("f", 64)
             })

    assert Repo.aggregate(Maestro.Effects.Effect, :count) == 0
  end

  test "cancels approval when the reviewed head is stale", %{
    proposal: proposal,
    revision: revision
  } do
    assert {:ok, decision} =
             DecisionRecorder.record(proposal, revision.revision_number, %{
               decision: "cancel_stale",
               approver_identity: "install-abc:jdoe",
               selected_comment_ids: [],
               rationale: "Pull request head changed",
               policy_snapshot_hash: String.duplicate("f", 64)
             })

    assert decision.final_review_state == nil
    assert Repo.get!(Maestro.Pipelines.Run, proposal.run_id).state == "stale"
    assert Repo.aggregate(Maestro.Effects.Effect, :count) == 0
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/reviews/decision_recorder_test.exs
```

Expected: FAIL with `function record/3 is undefined`.

- [ ] **Step 3: Implement decision recorder**

`DecisionRecorder.record/3` MUST:

- reject stale revision numbers with `{:error, :stale_revision}`
- require `final_review_state` in `~w(comment approve request_changes)` for approval decisions
- persist `selected_comment_ids` as JSON array of UUIDs
- update run state to `approved`, `rejected`, `running` (for regeneration), or `stale` (for `cancel_stale`) inside the same transaction
- prohibit effect creation for `reject`, `request_regeneration`, `mark_not_useful`, and `cancel_stale`
- append a `decision.recorded` audit entry through the `audit_recorder` dependency; tests inject `Maestro.Audit.FakeRecorder`, and the production wiring uses `Maestro.Audit` after Task 8

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/reviews/decision_recorder_test.exs
```

Expected: `4 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/reviews/decision_recorder.ex apps/core/test/maestro/reviews/decision_recorder_test.exs
git commit -m "$(cat <<'EOF'
feat: record partial approvals, rejections, and regeneration decisions

EOF
)"
```

---

### Task 5: Emergency stop persistence and enforcement hook

**Files:**
- Create: `apps/core/priv/repo/migrations/20260709260100_create_safety_settings.exs`
- Create: `apps/core/lib/maestro/settings/emergency_stop.ex`
- Modify: `apps/core/lib/maestro/application.ex`
- Test: `apps/core/test/maestro/settings/emergency_stop_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Settings.EmergencyStopTest do
  use Maestro.DataCase, async: true

  import Maestro.ReviewFixtures

  alias Maestro.Settings.EmergencyStop

  test "defaults to disabled" do
    assert EmergencyStop.enabled?() == false
  end

  test "enabled stop blocks effect authorization" do
    :ok = EmergencyStop.enable!("install-abc:jdoe", "halt posting")
    assert EmergencyStop.enabled?() == true
    assert {:error, :emergency_stop_enabled} = EmergencyStop.authorize_effect()
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/settings/emergency_stop_test.exs
```

Expected: FAIL with `module Maestro.Settings.EmergencyStop is not available`.

- [ ] **Step 3: Implement persisted emergency stop setting**

Create `apps/core/priv/repo/migrations/20260709260100_create_safety_settings.exs`:

```elixir
defmodule Maestro.Repo.Migrations.CreateSafetySettings do
  use Ecto.Migration

  def change do
    create table(:safety_settings, primary_key: false) do
      add :key, :string, primary_key: true
      add :enabled, :boolean, null: false, default: false
      add :actor, :string
      add :reason, :text
      add :changed_at, :utc_datetime_usec, null: false
      timestamps(type: :utc_datetime_usec)
    end
  end
end
```

Create `apps/core/lib/maestro/settings/emergency_stop.ex`:

```elixir
defmodule Maestro.Settings.EmergencyStop do
  use Ecto.Schema
  import Ecto.Changeset

  alias Maestro.Repo

  @primary_key {:key, :string, autogenerate: false}
  schema "safety_settings" do
    field :enabled, :boolean, default: false
    field :actor, :string
    field :reason, :string
    field :changed_at, :utc_datetime_usec
    timestamps(type: :utc_datetime_usec)
  end

  def enabled? do
    case Repo.get(__MODULE__, "emergency_stop") do
      %__MODULE__{enabled: enabled} -> enabled
      nil -> false
    end
  end

  def enable!(actor, reason), do: persist!(true, actor, reason)
  def disable!(actor, reason), do: persist!(false, actor, reason)

  def authorize_effect do
    if enabled?(), do: {:error, :emergency_stop_enabled}, else: :ok
  end

  defp persist!(enabled, actor, reason) do
    now = DateTime.utc_now()

    %__MODULE__{key: "emergency_stop"}
    |> changeset(%{enabled: enabled, actor: actor, reason: reason, changed_at: now})
    |> Repo.insert!(
      on_conflict: [
        set: [enabled: enabled, actor: actor, reason: reason, changed_at: now, updated_at: now]
      ],
      conflict_target: :key
    )

    :ok
  end

  defp changeset(setting, attrs) do
    setting
    |> cast(attrs, [:enabled, :actor, :reason, :changed_at])
    |> validate_required([:enabled, :actor, :reason, :changed_at])
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/settings/emergency_stop_test.exs
```

Expected: `2 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/priv/repo/migrations/20260709260100_create_safety_settings.exs apps/core/lib/maestro/settings/emergency_stop.ex apps/core/test/maestro/settings/emergency_stop_test.exs apps/core/lib/maestro/application.ex
git commit -m "$(cat <<'EOF'
feat: add persisted emergency stop gate for external effects

EOF
)"
```

---

### Task 6: Effect validator for head, secrets, lines, and content

**Files:**
- Create: `apps/core/lib/maestro/effects/validator.ex`
- Test: `apps/core/test/maestro/effects/validator_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Effects.ValidatorTest do
  use ExUnit.Case, async: true

  alias Maestro.Effects.Validator

  test "rejects stale head revision" do
    decision = %{final_review_state: "approve"}
    context = %{reviewed_head_sha: "aaa", current_head_sha: "bbb", open?: true}

    assert {:error, :stale_head} =
             Validator.validate_for_apply(decision, %{summary: "", inline_comments: []}, context, policy())
  end

  test "rejects secret-like content in summary" do
    decision = %{final_review_state: "comment"}
    context = %{reviewed_head_sha: "aaa", current_head_sha: "aaa", open?: true}

    assert {:error, :secret_detected} =
             Validator.validate_for_apply(
               decision,
               %{summary: "token=ghp_supersecret", inline_comments: []},
               context,
               policy()
             )
  end

  test "rejects invalid inline path or line" do
    decision = %{final_review_state: "request_changes"}
    context = %{reviewed_head_sha: "aaa", current_head_sha: "aaa", open?: true, changed_files: %{"lib/a.ex" => [10]}}

    assert {:error, :invalid_inline_reference} =
             Validator.validate_for_apply(
               decision,
               %{
                 summary: "Please fix",
                 inline_comments: [%{path: "lib/missing.ex", line: 10, body: "missing"}]
               },
               context,
               policy()
             )
  end

  defp policy do
    %{
      redaction: %{
        private_path_patterns: [],
        personal_identifiers: [],
        env_file_globs: [".env", ".env.*"]
      }
    }
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/effects/validator_test.exs
```

Expected: FAIL with `function validate_for_apply/4 is undefined`.

- [ ] **Step 3: Implement validator**

Create `apps/core/lib/maestro/effects/validator.ex`:

```elixir
defmodule Maestro.Effects.Validator do
  alias Maestro.Context.Redaction.Rules

  @review_states ~w(comment approve request_changes)

  def validate_for_apply(decision, approved_content, context, policy) do
    with :ok <- validate_open(context),
         :ok <- validate_head(context),
         :ok <- validate_review_state(decision),
         :ok <- validate_content(approved_content, policy),
         :ok <- validate_inline_comments(approved_content.inline_comments, context.changed_files) do
      :ok
    end
  end

  defp validate_open(%{open?: true}), do: :ok
  defp validate_open(_context), do: {:error, :closed_pull_request}

  defp validate_head(%{reviewed_head_sha: sha, current_head_sha: sha}), do: :ok
  defp validate_head(_context), do: {:error, :stale_head}

  defp validate_review_state(%{final_review_state: state}) when state in @review_states, do: :ok
  defp validate_review_state(_decision), do: {:error, :invalid_review_state}

  defp validate_content(content, policy) do
    values = [content.summary | Enum.map(content.inline_comments, & &1.body)]

    if Enum.any?(values, &secret_or_identifier?(&1, policy.redaction)) do
      {:error, :secret_detected}
    else
      :ok
    end
  end

  defp secret_or_identifier?(text, redaction) do
    Rules.match_secret_patterns(text) != [] or
      Rules.match_personal_identifiers(text, redaction) != []
  end

  defp validate_inline_comments(comments, changed_files) do
    if Enum.all?(comments, &valid_inline_comment?(&1, changed_files)) do
      :ok
    else
      {:error, :invalid_inline_reference}
    end
  end

  defp valid_inline_comment?(comment, changed_files) do
    comment.line in Map.get(changed_files, comment.path, [])
  end
end
```

The only public validation entry point is `validate_for_apply/4`. Plan 7 extends
the `Rules` catalog consumed here; it does not add a second validator API.

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/effects/validator_test.exs
```

Expected: `3 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/effects/validator.ex apps/core/test/maestro/effects/validator_test.exs
git commit -m "$(cat <<'EOF'
feat: validate effect payloads against head, secrets, and inline lines

EOF
)"
```

---

### Task 7: Hidden effect marker and idempotency key

**Files:**
- Create: `apps/core/lib/maestro/effects/marker.ex`
- Test: `apps/core/test/maestro/effects/marker_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Effects.MarkerTest do
  use ExUnit.Case, async: true

  alias Maestro.Effects.Marker

  test "embeds hidden marker in review body" do
    effect_id = "11111111-1111-1111-1111-111111111111"
    body = Marker.embed("Summary text", effect_id)
    assert body =~ "Summary text"
    assert body =~ "<!-- maestro:effect:11111111-1111-1111-1111-111111111111 -->"
  end

  test "extracts marker from GitHub review body" do
    body = "Looks good\n<!-- maestro:effect:22222222-2222-2222-2222-222222222222 -->"
    assert Marker.extract(body) == "22222222-2222-2222-2222-222222222222"
  end

  test "builds stable idempotency key from decision and revision" do
    key = Marker.idempotency_key("decision-id", "revision-id")
    assert key == "github-review:decision-id:revision-id"
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/effects/marker_test.exs
```

Expected: FAIL with `module Maestro.Effects.Marker is not available`.

- [ ] **Step 3: Implement marker helpers**

Create `apps/core/lib/maestro/effects/marker.ex`:

```elixir
defmodule Maestro.Effects.Marker do
  @marker_regex ~r/<!-- maestro:effect:([0-9a-f-]{36}) -->/

  def embed(body, effect_id) do
    body <> "\n<!-- maestro:effect:#{effect_id} -->"
  end

  def extract(body) when is_binary(body) do
    case Regex.run(@marker_regex, body) do
      [_, effect_id] -> effect_id
      _missing -> nil
    end
  end

  def idempotency_key(decision_id, revision_id) do
    "github-review:#{decision_id}:#{revision_id}"
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/effects/marker_test.exs
```

Expected: `3 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/effects/marker.ex apps/core/test/maestro/effects/marker_test.exs
git commit -m "$(cat <<'EOF'
feat: add hidden GitHub review marker and effect idempotency keys

EOF
)"
```

---

### Task 8: Hash-chained audit writer

**Files:**
- Create: `apps/core/lib/maestro/audit/chain.ex`
- Create: `apps/core/lib/maestro/audit.ex`
- Test: `apps/core/test/maestro/audit/chain_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Audit.ChainTest do
  use Maestro.DataCase, async: true

  import Maestro.ReviewFixtures

  alias Maestro.Audit

  test "chains entry hashes in insertion order" do
    {:ok, first} = Audit.record!(%{actor: "install-abc:jdoe", action: "decision.recorded", target_type: "decision", target_id: Ecto.UUID.generate(), payload: %{decision: "reject"}})
    {:ok, second} = Audit.record!(%{actor: "install-abc:jdoe", action: "effect.failed", target_type: "effect", target_id: Ecto.UUID.generate(), payload: %{reason: "stale_head"}})

    assert second.previous_hash == first.entry_hash
    assert second.entry_hash == Audit.hash_payload(second.previous_hash, second.payload_hash)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/audit/chain_test.exs
```

Expected: FAIL with `function record!/1 is undefined`.

- [ ] **Step 3: Implement hash chain**

```elixir
defmodule Maestro.Audit.Chain do
  def hash_payload(previous_hash, payload_hash) do
    :crypto.hash(:sha256, previous_hash <> ":" <> payload_hash)
    |> Base.encode16(case: :lower)
  end
end
```

`Maestro.Audit.record!/1` loads the latest `entry_hash` (or `String.duplicate("0", 64)` for genesis), computes `payload_hash` from canonical JSON, stores `previous_hash` and `entry_hash`, and returns `{:ok, entry}`.

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/audit/chain_test.exs
```

Expected: `1 test, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/audit.ex apps/core/lib/maestro/audit/chain.ex apps/core/test/maestro/audit/chain_test.exs
git commit -m "$(cat <<'EOF'
feat: append hash-chained audit entries for decisions and effects

EOF
)"
```

---

### Task 9: GhReviewEffectConnector with machine-readable fixtures

**Files:**
- Create: `apps/core/lib/maestro/connectors/source_control_effect.ex`
- Create: `apps/core/lib/maestro/connectors/github/gh_review_effect_connector.ex`
- Create: `apps/core/test/support/fake_gh_review_effect.ex`
- Create fixture JSON files under `apps/core/test/support/fixtures/gh/`
- Test: `apps/core/test/maestro/connectors/github/gh_review_effect_connector_test.exs`

- [ ] **Step 1: Write the failing contract test**

```elixir
defmodule Maestro.Connectors.GitHub.GhReviewEffectConnectorTest do
  use ExUnit.Case, async: true

  alias Maestro.Connectors.GitHub.GhReviewEffectConnector

  @fixture_root Path.expand("../../../support/fixtures/gh", __DIR__)

  setup do
    fake = Path.expand("../../../support/fake_gh_review_effect.ex", __DIR__)
    env = [{"MAESTRO_FAKE_GH_FIXTURE_ROOT", @fixture_root}]
    {:ok, fake: fake, env: env}
  end

  test "submits formal review using gh api json input", %{fake: fake, env: env} do
    request = %{
      owner: "acme",
      repo: "web",
      pull_number: 42,
      event: "APPROVE",
      body: "Looks good\n<!-- maestro:effect:33333333-3333-3333-3333-333333333333 -->",
      comments: [%{path: "lib/a.ex", line: 10, body: "Please rename"}],
      head_sha: "sha-head"
    }

    assert {:ok, %{external_review_id: "review-99"}} =
             GhReviewEffectConnector.submit_review(request, executable: fake, env: env, fixture: "review_submit_success")
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
chmod +x apps/core/test/support/fake_gh_review_effect.ex
cd apps/core && mix test test/maestro/connectors/github/gh_review_effect_connector_test.exs
```

Expected: FAIL with `function submit_review/2 is undefined`.

- [ ] **Step 3: Implement behaviour, fake executable, and connector**

```elixir
# apps/core/lib/maestro/connectors/source_control_effect.ex
defmodule Maestro.Connectors.SourceControlEffect do
  @callback submit_review(map(), keyword()) :: {:ok, map()} | {:error, term()}
end
```

```elixir
# apps/core/lib/maestro/connectors/github/gh_review_effect_connector.ex
defmodule Maestro.Connectors.GitHub.GhReviewEffectConnector do
  @behaviour Maestro.Connectors.SourceControlEffect

  alias Maestro.Connectors.{CommandSpec, Runner}

  def submit_review(request, opts \\ []) do
    executable = Keyword.get(opts, :executable, "gh")
    payload = %{
      "commit_id" => request.head_sha,
      "body" => request.body,
      "event" => request.event,
      "comments" => Enum.map(request.comments, &%{"path" => &1.path, "line" => &1.line, "body" => &1.body})
    }

    with {:ok, input_path} <- write_input(payload),
         result <- run(executable, request, input_path, opts) do
      File.rm(input_path)
      normalize_response(result)
    end
  end

  defp run(executable, request, input_path, opts) do
    environment =
      opts
      |> Keyword.get(:env, [])
      |> Map.new()
      |> maybe_put_fixture(Keyword.get(opts, :fixture))

    spec =
      CommandSpec.new!(%{
        capability: :gh_submit_review,
        executable: executable,
        args: [
          "api",
          "repos/#{request.owner}/#{request.repo}/pulls/#{request.pull_number}/reviews",
          "--method",
          "POST",
          "--input",
          input_path
        ],
        cwd: System.tmp_dir!(),
        env: environment,
        timeout_ms: 30_000,
        max_stdout_bytes: 1_048_576,
        max_stderr_bytes: 262_144
      })

    Runner.run(spec, allowlist: Map.keys(environment))
  end

  defp write_input(payload) do
    path =
      Path.join(
        System.tmp_dir!(),
        "maestro-review-#{System.unique_integer([:positive, :monotonic])}.json"
      )

    with :ok <- File.write(path, Jason.encode!(payload), [:exclusive]),
         :ok <- File.chmod(path, 0o600) do
      {:ok, path}
    end
  end

  defp maybe_put_fixture(environment, nil), do: environment

  defp maybe_put_fixture(environment, fixture) do
    Map.put(environment, "MAESTRO_FAKE_GH_FIXTURE", fixture)
  end

  defp normalize_response({:ok, %{stdout: stdout}}) do
    with {:ok, %{"id" => id}} <- Jason.decode(stdout) do
      {:ok, %{external_review_id: to_string(id)}}
    else
      _invalid -> {:error, :unsupported_output}
    end
  end

  defp normalize_response({:error, code, _metadata}), do: {:error, code}
end
```

```elixir
# apps/core/test/support/fake_gh_review_effect.ex
#!/usr/bin/env elixir
fixture_root = System.fetch_env!("MAESTRO_FAKE_GH_FIXTURE_ROOT")
fixture_name = System.fetch_env!("MAESTRO_FAKE_GH_FIXTURE")
path = Path.join(fixture_root, "#{fixture_name}.json")
IO.write(File.read!(path))
```

Fixture `review_submit_success.json`:

```json
{"id": "review-99", "state": "APPROVED", "body": "Looks good"}
```

The connector MUST parse JSON only; human-formatted `gh` output is rejected with `{:error, :unsupported_output}`.

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/connectors/github/gh_review_effect_connector_test.exs
```

Expected: `1 test, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/connectors/source_control_effect.ex \
  apps/core/lib/maestro/connectors/github/gh_review_effect_connector.ex \
  apps/core/test/support/fake_gh_review_effect.ex \
  apps/core/test/support/fixtures/gh \
  apps/core/test/maestro/connectors/github/gh_review_effect_connector_test.exs
git commit -m "$(cat <<'EOF'
feat: add machine-readable GhReviewEffectConnector with fake gh fixtures

EOF
)"
```

---

### Task 10: Effect Manager as sole mutation boundary

**Files:**
- Create: `apps/core/lib/maestro/effects/manager.ex`
- Test: `apps/core/test/maestro/effects/manager_test.exs`

- [ ] **Step 1: Write failing exactly-once, stale-head, and emergency-stop tests**

```elixir
defmodule Maestro.Effects.ManagerTest do
  use Maestro.DataCase, async: true

  import Maestro.ReviewFixtures

  alias Maestro.Effects.Manager
  alias Maestro.Settings.EmergencyStop

  setup do
    run = insert_run!(state: "approved", reviewed_head_sha: "sha-a")
    decision = insert_decision!(run_id: run.id, final_review_state: "approve")
    %{run: run, decision: decision}
  end

  test "applies exactly one effect for an approved decision", %{run: run, decision: decision} do
    assert {:ok, effect} = Manager.apply_for_decision(decision.id, head_sha: "sha-a", connector: fake_connector())
    assert effect.state == "applied"
    assert {:error, :already_applied} = Manager.apply_for_decision(decision.id, head_sha: "sha-a", connector: fake_connector())
  end

  test "rejects stale head before apply", %{decision: decision} do
    assert {:error, :stale_head} = Manager.apply_for_decision(decision.id, head_sha: "sha-b", connector: fake_connector())
  end

  test "rejects when emergency stop enabled", %{decision: decision} do
    EmergencyStop.enable!("install-abc:jdoe", "stop")
    assert {:error, :emergency_stop_enabled} = Manager.apply_for_decision(decision.id, head_sha: "sha-a", connector: fake_connector())
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/effects/manager_test.exs
```

Expected: FAIL with `function apply_for_decision/2 is undefined`.

- [ ] **Step 3: Implement Effect Manager**

`Maestro.Effects.Manager` MUST:

- be the only module calling `GhReviewEffectConnector`
- check emergency stop before `authorized` and again before `applying`
- create an `effects` row in `proposed`, move through `validated`, `authorized`, `applying`
- refuse duplicate `idempotency_key`
- map `final_review_state` to GitHub events: `comment` → `COMMENT`, `approve` → `APPROVE`, `request_changes` → `REQUEST_CHANGES`
- embed marker with effect UUID
- write audit entries for `effect.authorized`, `effect.applied`, `effect.failed`
- update run state to `applied` on success

Use exhaustive `case`/`cond` with `never` default for effect states.

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/effects/manager_test.exs
```

Expected: `3 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/effects/manager.ex apps/core/test/maestro/effects/manager_test.exs
git commit -m "$(cat <<'EOF'
feat: enforce exactly-once GitHub review application through Effect Manager

EOF
)"
```

---

### Task 11: Uncertain effect reconciliation

**Files:**
- Create: `apps/core/lib/maestro/effects/reconciler.ex`
- Test: `apps/core/test/maestro/effects/reconciler_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Effects.ReconcilerTest do
  use Maestro.DataCase, async: true

  import Maestro.ReviewFixtures

  alias Maestro.Effects.Reconciler

  test "reconciles uncertain effect when marker exists on GitHub" do
    effect = insert_effect!(state: "uncertain", marker: "<!-- maestro:effect:44444444-4444-4444-4444-444444444444 -->")
    reviews = [%{"id" => "review-77", "body" => "posted\n<!-- maestro:effect:44444444-4444-4444-4444-444444444444 -->"}]

    assert {:ok, reconciled} = Reconciler.reconcile(effect, reviews)
    assert reconciled.state == "reconciled"
    assert reconciled.external_review_id == "review-77"
  end

  test "does not retry uncertain effect before reconciliation attempt" do
    effect = insert_effect!(state: "uncertain")
    assert {:error, :must_reconcile_first} = Reconciler.authorize_retry(effect)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/effects/reconciler_test.exs
```

Expected: FAIL with `function reconcile/2 is undefined`.

- [ ] **Step 3: Implement reconciler**

Create `apps/core/lib/maestro/effects/reconciler.ex`:

```elixir
defmodule Maestro.Effects.Reconciler do
  alias Maestro.Effects.Effect
  alias Maestro.Repo

  def reconcile(%Effect{state: "uncertain"} = effect, reviews) when is_list(reviews) do
    case Enum.find(reviews, &marker_present?(&1, effect.marker)) do
      nil -> update(effect, %{state: "failed", error_code: "marker_not_found"})
      review -> update(effect, %{state: "reconciled", external_review_id: to_string(review["id"])})
    end
  end

  def authorize_retry(%Effect{state: "uncertain"}), do: {:error, :must_reconcile_first}
  def authorize_retry(%Effect{state: state}) when state in ["failed", "reconciled"], do: :ok
  def authorize_retry(_effect), do: {:error, :retry_not_allowed}

  defp marker_present?(review, marker) do
    case Map.get(review, "body") do
      body when is_binary(body) -> String.contains?(body, marker)
      _missing -> false
    end
  end

  defp update(effect, attrs) do
    effect
    |> Effect.changeset(attrs)
    |> Repo.update()
  end
end
```

The orchestration layer calls the existing Plan 3
`GhSourceControlConnector.fetch_conversation/3`, extracts
`conversation.reviews`, and passes that list to `Reconciler.reconcile/2`.
`Reconciler` does not introduce a second source-control reader callback.

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/effects/reconciler_test.exs
```

Expected: `2 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/effects/reconciler.ex apps/core/test/maestro/effects/reconciler_test.exs
git commit -m "$(cat <<'EOF'
feat: reconcile uncertain GitHub review effects before retry

EOF
)"
```

---

### Task 12: Pipeline effect stages and follow-up registration

**Files:**
- Create: `apps/core/lib/maestro/pipelines/stages/effect_validation.ex`
- Create: `apps/core/lib/maestro/pipelines/stages/effect_application.ex`
- Create: `apps/core/lib/maestro/pipelines/stages/follow_up_registration.ex`
- Create: `apps/core/lib/maestro/follow_up/cursor.ex`
- Create: `apps/core/priv/repo/migrations/20260709260200_create_follow_up_cursors.exs`
- Modify: `apps/core/lib/maestro/pipelines.ex`
- Modify: `apps/core/test/support/review_fixtures.ex`
- Test: `apps/core/test/maestro/pipelines/effect_flow_integration_test.exs`

- [ ] **Step 1: Write failing integration test**

```elixir
defmodule Maestro.Pipelines.EffectFlowIntegrationTest do
  use Maestro.DataCase, async: false

  import Maestro.ReviewFixtures

  alias Maestro.Pipelines

  test "approved run completes effect application and registers follow-up" do
    run = insert_run!(state: "approved")
    decision = insert_decision!(run_id: run.id, final_review_state: "comment")

    assert :ok = Pipelines.run_ready_stage(run.id, head_sha: "sha-a", connector: fake_connector())

    assert Repo.get!(Maestro.Pipelines.Run, run.id).state == "applied"
    assert Repo.one!(from c in Maestro.FollowUp.Cursor, where: c.run_id == ^run.id)
    assert (Repo.one!(from e in Maestro.Effects.Effect, where: e.decision_id == ^decision.id)).state in [
             "applied",
             "reconciled"
           ]
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/pipelines/effect_flow_integration_test.exs
```

Expected: FAIL because stages are not registered.

- [ ] **Step 3: Wire stages into pipeline graph after `approval_wait`**

Create
`apps/core/priv/repo/migrations/20260709260200_create_follow_up_cursors.exs`:

```elixir
defmodule Maestro.Repo.Migrations.CreateFollowUpCursors do
  use Ecto.Migration

  def change do
    create table(:follow_up_cursors, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :run_id, references(:pipeline_runs, type: :binary_id, on_delete: :delete_all),
        null: false

      add :repository_id, references(:repositories, type: :binary_id, on_delete: :delete_all),
        null: false

      add :pull_request_number, :integer, null: false
      add :last_head_sha, :string, null: false
      add :conversation_checkpoint, :map, null: false, default: %{}
      add :checks_checkpoint, :map, null: false, default: %{}
      add :last_scanned_at, :utc_datetime_usec
      add :active, :boolean, null: false, default: true
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:follow_up_cursors, [:run_id])
    create index(:follow_up_cursors, [:active, :last_scanned_at])
  end
end
```

Create `apps/core/lib/maestro/follow_up/cursor.ex`:

```elixir
defmodule Maestro.FollowUp.Cursor do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "follow_up_cursors" do
    field :pull_request_number, :integer
    field :last_head_sha, :string
    field :conversation_checkpoint, :map, default: %{}
    field :checks_checkpoint, :map, default: %{}
    field :last_scanned_at, :utc_datetime_usec
    field :active, :boolean, default: true
    belongs_to :run, Maestro.Pipelines.Run
    belongs_to :repository, Maestro.Repositories.Repository
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(cursor, attrs) do
    cursor
    |> cast(attrs, [
      :run_id,
      :repository_id,
      :pull_request_number,
      :last_head_sha,
      :conversation_checkpoint,
      :checks_checkpoint,
      :last_scanned_at,
      :active
    ])
    |> validate_required([
      :run_id,
      :repository_id,
      :pull_request_number,
      :last_head_sha,
      :conversation_checkpoint,
      :checks_checkpoint,
      :active
    ])
    |> unique_constraint(:run_id)
  end
end
```

Stage order:

1. `effect_validation` — runs `Maestro.Effects.Validator`
2. `effect_application` — runs `Maestro.Effects.Manager`
3. `follow_up_registration` — creates `Maestro.FollowUp.Cursor`

Extend `Maestro.ReviewFixtures`:

```elixir
def insert_follow_up_cursor!(attrs \\ []) do
  attributes = Map.new(attrs)
  repository = Map.get_lazy(attributes, :repository, &Maestro.RepositoriesFixtures.repository_fixture/0)
  opportunity = Maestro.DiscoveryFixtures.opportunity_fixture(%{repository: repository})
  {:ok, default_run} = Maestro.Pipelines.create_run_for_opportunity(opportunity.id)
  run = Map.get(attributes, :run, default_run)

  defaults = %{
    run_id: run.id,
    repository_id: repository.id,
    pull_request_number: 42,
    last_head_sha: "abc123",
    conversation_checkpoint: %{},
    checks_checkpoint: %{},
    active: true
  }

  cursor_attrs = attributes |> Map.drop([:repository, :run]) |> then(&Map.merge(defaults, &1))

  %Maestro.FollowUp.Cursor{}
  |> Maestro.FollowUp.Cursor.changeset(cursor_attrs)
  |> Maestro.Repo.insert!()
end
```

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/pipelines/effect_flow_integration_test.exs
```

Expected: `1 test, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/pipelines/stages/effect_validation.ex \
  apps/core/lib/maestro/pipelines/stages/effect_application.ex \
  apps/core/lib/maestro/pipelines/stages/follow_up_registration.ex \
  apps/core/lib/maestro/follow_up/cursor.ex \
  apps/core/priv/repo/migrations/20260709260200_create_follow_up_cursors.exs \
  apps/core/lib/maestro/pipelines.ex \
  apps/core/test/support/review_fixtures.ex \
  apps/core/test/maestro/pipelines/effect_flow_integration_test.exs
git commit -m "$(cat <<'EOF'
feat: wire effect validation, application, and follow-up pipeline stages

EOF
)"
```

---

### Task 13: Follow-up scanner for head, comments, CI, merge, and close

**Files:**
- Modify: `apps/core/lib/maestro/follow_up/cursor.ex`
- Create: `apps/core/lib/maestro/follow_up/scanner.ex`
- Create: `apps/core/lib/maestro/follow_up.ex`
- Test: `apps/core/test/maestro/follow_up/scanner_test.exs`

- [ ] **Step 1: Write failing scanner tests**

```elixir
defmodule Maestro.FollowUp.ScannerTest do
  use Maestro.DataCase, async: true

  import Maestro.ReviewFixtures

  alias Maestro.FollowUp.Scanner

  test "emits synchronize event when head changes" do
    cursor = insert_follow_up_cursor!(last_head_sha: "old")
    snapshot = load_fixture!("pr_head_changed.json")

    assert {:ok, events} = Scanner.scan(cursor, snapshot)
    assert Enum.any?(events, &(&1.event_type == "pull_request_synchronize"))
  end

  test "detects replies, ci changes, merge, and close" do
    cursor = insert_follow_up_cursor!()
    for fixture <- ["pr_comments_replied.json", "pr_checks_changed.json", "pr_merged.json", "pr_closed.json"] do
      snapshot = load_fixture!(fixture)
      assert {:ok, events} = Scanner.scan(cursor, snapshot)
      assert events != []
    end
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro/follow_up/scanner_test.exs
```

Expected: FAIL with `function scan/2 is undefined`.

- [ ] **Step 3: Implement scanner**

Compare persisted snapshot fields:

- `head_sha`
- review comment thread IDs and reply counts
- check rollup states
- `merged_at`
- `closed_at`

Convert cursor and GitHub snapshot data into the Plan 3 snapshot shape, call
`Maestro.Events.SnapshotComparator.diff/2`, and persist each candidate through
`Maestro.Events.append/1`. `Scanner.scan/2` returns the inserted
`NormalizedEvent` structs, whose `event_type` is the persisted snake_case
string (for example, `"pull_request_synchronize"`); duplicates are omitted.
Update the cursor only after all event inserts succeed.

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro/follow_up/scanner_test.exs
```

Expected: `2 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/follow_up.ex apps/core/lib/maestro/follow_up/scanner.ex apps/core/lib/maestro/follow_up/cursor.ex apps/core/test/maestro/follow_up/scanner_test.exs
git commit -m "$(cat <<'EOF'
feat: detect PR head, comment, CI, merge, and close follow-up changes

EOF
)"
```

---

### Task 14: OpenAPI and JSON controllers for proposals, decisions, effects, audit, emergency stop

**Files:**
- Create: `apps/core/lib/maestro_web/schemas/review_api.ex`
- Create controllers listed in File Map
- Modify: `apps/core/lib/maestro_web/router.ex`, `apps/core/lib/maestro_web/api_spec.ex`
- Modify: `apps/core/lib/maestro_web/json/run_json.ex`, `apps/core/lib/maestro_web/schemas/run_api.ex`
- Modify: `apps/core/lib/maestro/reviews.ex`
- Test: `apps/core/test/maestro_web/controllers/proposal_controller_test.exs`

- [ ] **Step 1: Write failing controller tests**

```elixir
defmodule MaestroWeb.ProposalControllerTest do
  use MaestroWeb.ConnCase, async: true

  test "POST /api/v1/proposals/:id/revisions returns 409 on stale revision", %{conn: conn} do
    proposal = insert_proposal!(current_revision_number: 2)
    conn =
      conn
      |> authenticated_conn()
      |> post(~p"/api/v1/proposals/#{proposal.id}/revisions", %{
        expected_revision_number: 1,
        summary: "late"
      })

    assert json_response(conn, 409)["error"] == "stale_revision"
  end

  test "POST /api/v1/decisions records explicit review state", %{conn: conn} do
    proposal = insert_proposal!(current_revision_number: 1)
    revision = insert_revision!(proposal_id: proposal.id, revision_number: 1)

    conn =
      conn
      |> authenticated_conn()
      |> post(~p"/api/v1/decisions", %{
          proposal_id: proposal.id,
          expected_revision_number: 1,
          decision: "edit_and_approve",
          final_review_state: "request_changes",
          selected_comment_ids: []
        })

    assert %{"final_review_state" => "request_changes"} = json_response(conn, 201)
  end

  test "run response links to its proposal", %{conn: conn} do
    proposal = insert_proposal!()

    conn =
      conn
      |> authenticated_conn()
      |> get(~p"/api/v1/runs/#{proposal.run_id}")

    assert json_response(conn, 200)["data"]["proposal_id"] == proposal.id
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro_web/controllers/proposal_controller_test.exs
```

Expected: FAIL with route not found.

- [ ] **Step 3: Implement routes and controllers**

Router additions:

```elixir
scope "/api/v1", MaestroWeb do
  pipe_through [:api, :api_authenticated]

  resources "/proposals", ProposalController, only: [:show]
  resources "/decisions", DecisionController, only: [:show]
  resources "/effects", EffectController, only: [:show]
  get "/audit", AuditController, :index
  get "/settings/emergency-stop", EmergencyStopController, :show
end

scope "/api/v1", MaestroWeb do
  pipe_through [:api, :api_authenticated_mutating]

  post "/proposals/:proposal_id/revisions", ProposalController, :create_revision
  post "/decisions", DecisionController, :create
  put "/settings/emergency-stop", EmergencyStopController, :update
end
```

Controllers delegate to domain modules only. No controller calls `gh` directly.
`DecisionController.create/2` ignores any client-supplied identity and derives
`approver_identity` from `Maestro.Installation.approver_identity/0`. It loads
the proposal's run through `Pipelines.get_run!/1` and uses the run's immutable
`effective_policy_hash` as `policy_snapshot_hash`. The client must send only
`proposal_id`, `expected_revision_number`, `decision`,
`final_review_state` when applicable, and `selected_comment_ids`.

Extend Plan 4's run JSON and OpenAPI `RunResponse` with nullable
`proposal_id`, `pull_request_label`, and `reviewed_head_sha`. `RunJSON` resolves
the proposal through
`Maestro.Reviews.get_proposal_by_run_id/1`; a run awaiting approval therefore
provides the stable link, proposal PR identity, and reviewed head used by the
pending queue and run detail UI.

```elixir
def get_proposal_by_run_id(run_id) do
  Maestro.Repo.get_by(Maestro.Reviews.Proposal, run_id: run_id)
end
```

Regenerate OpenAPI bundle and React types:

```bash
cd apps/core && mix maestro.openapi.export
cd ../web && pnpm generate:api
```

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro_web/controllers/proposal_controller_test.exs
```

Expected: `3 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/reviews.ex apps/core/lib/maestro_web/controllers apps/core/lib/maestro_web/router.ex apps/core/lib/maestro_web/api_spec.ex apps/core/lib/maestro_web/schemas/review_api.ex apps/core/lib/maestro_web/json/run_json.ex apps/core/lib/maestro_web/schemas/run_api.ex apps/web/src/api/generated.ts apps/core/test/maestro_web/controllers/proposal_controller_test.exs
git commit -m "$(cat <<'EOF'
feat: expose proposal, decision, effect, audit, and emergency-stop APIs

EOF
)"
```

---

### Task 15: SSE persisted-state notifications

**Files:**
- Create: `apps/core/lib/maestro_web/controllers/event_stream_controller.ex`
- Create: `apps/core/lib/maestro_web/channels/run_events.ex`
- Modify: `apps/core/lib/maestro_web/router.ex`, decision/effect modules to broadcast after commit
- Modify: `apps/core/lib/maestro_web/api_spec.ex`
- Modify: `apps/core/test/support/conn_case.ex`
- Test: `apps/core/test/maestro_web/controllers/event_stream_controller_test.exs`

- [ ] **Step 1: Write failing SSE test**

```elixir
defmodule MaestroWeb.EventStreamControllerTest do
  use MaestroWeb.ConnCase, async: false

  test "streams persisted run state after decision commit" do
    run = insert_run!(state: "awaiting_approval")

    stream_conn =
      build_conn()
      |> authenticated_conn()
      |> get(~p"/api/v1/events/stream?run_id=#{run.id}")
    assert stream_conn.status == 200
    assert get_resp_header(stream_conn, "content-type") == ["text/event-stream"]

    {:ok, _decision} = Maestro.Reviews.DecisionRecorder.record(insert_proposal!(run_id: run.id), 1, %{decision: "reject", approver_identity: "install-abc:jdoe", selected_comment_ids: [], policy_snapshot_hash: String.duplicate("g", 64)})

    assert {:ok, event} = read_sse_event(stream_conn)
    assert event["type"] == "run.state_changed"
    assert event["run_id"] == run.id
    assert event["state"] == "rejected"
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/core && mix test test/maestro_web/controllers/event_stream_controller_test.exs
```

Expected: FAIL with `404` or missing stream helper.

- [ ] **Step 3: Implement SSE controller**

Broadcast only after SQLite transaction commit via `MaestroWeb.RunEvents.broadcast/1`. Event payload includes persisted IDs and enum states, never speculative values.

Register the authenticated read route:

```elixir
scope "/api/v1", MaestroWeb do
  pipe_through [:api, :api_authenticated]
  get "/events/stream", EventStreamController, :show
end
```

`EventStreamController.show/2` requires a UUID `run_id` query parameter and
returns `422` before subscribing when it is missing or invalid. Document this
endpoint in `MaestroWeb.ApiSpec` with a required `run_id` query parameter and a
`200 text/event-stream` response. The React `EventSource` helper is handwritten
because OpenAPI JSON client generation does not model a long-lived SSE stream.

Add this test-only receiver to `MaestroWeb.ConnCase` and import it from the
case template's `using` quote:

```elixir
def read_sse_event(_conn) do
  receive do
    {:run_event, event} -> {:ok, event}
  after
    1_000 -> {:error, :timeout}
  end
end
```

`EventStreamController` subscribes the request process to
`MaestroWeb.RunEvents` for the requested `run_id`; `broadcast/1` emits the
`{:run_event, event}` tuple before encoding the same event as an SSE data frame.

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/core && mix test test/maestro_web/controllers/event_stream_controller_test.exs
```

Expected: `1 test, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro_web/controllers/event_stream_controller.ex apps/core/lib/maestro_web/channels/run_events.ex apps/core/test/maestro_web/controllers/event_stream_controller_test.exs apps/core/lib/maestro_web/router.ex apps/core/lib/maestro_web/api_spec.ex apps/core/test/support/conn_case.ex
git commit -m "$(cat <<'EOF'
feat: stream persisted run and approval state over SSE

EOF
)"
```

---

### Task 16: Sanitized Markdown utility

**Files:**
- Create: `apps/web/src/lib/sanitizeMarkdown.ts`
- Create: `apps/web/src/lib/sanitizeMarkdown.test.ts`
- Modify: `apps/web/package.json`

- [ ] **Step 1: Write failing Vitest**

```typescript
import { describe, expect, it } from "vitest";
import { renderSanitizedMarkdown } from "./sanitizeMarkdown";

describe("renderSanitizedMarkdown", () => {
  it("renders markdown without raw html or scripts", () => {
    const html = renderSanitizedMarkdown(
      '# Title\n<script>alert(1)</script>\n[click](javascript:alert(1))'
    );
    expect(html).toContain("<h1>Title</h1>");
    expect(html).not.toContain("<script");
    expect(html).not.toContain("javascript:");
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/web && pnpm exec vitest run src/lib/sanitizeMarkdown.test.ts
```

Expected: FAIL with `Cannot find module './sanitizeMarkdown'`.

- [ ] **Step 3: Add sanitizer implementation**

```bash
cd apps/web && pnpm add marked dompurify && pnpm add -D @types/dompurify
```

```typescript
import DOMPurify from "dompurify";
import { marked } from "marked";

const ALLOWED_TAGS = ["p", "strong", "em", "code", "pre", "ul", "ol", "li", "h1", "h2", "h3", "blockquote", "a"];
const ALLOWED_ATTR = ["href", "title"];

export function renderSanitizedMarkdown(source: string): string {
  const rendered = marked.parse(source, { async: false });

  if (typeof rendered !== "string") {
    throw new Error("Synchronous Markdown rendering returned a non-string result");
  }

  return DOMPurify.sanitize(rendered, {
    ALLOWED_TAGS,
    ALLOWED_ATTR,
    ALLOW_DATA_ATTR: false,
  });
}
```

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/web && pnpm exec vitest run src/lib/sanitizeMarkdown.test.ts
```

Expected: `1 passed`.

- [ ] **Step 5: Commit**

```bash
git add apps/web/package.json pnpm-lock.yaml apps/web/src/lib/sanitizeMarkdown.ts apps/web/src/lib/sanitizeMarkdown.test.ts
git commit -m "$(cat <<'EOF'
feat: add sanitized markdown rendering for untrusted review text

EOF
)"
```

---

### Task 17: React opportunity dashboard and run detail views

**Files:**
- Create: `apps/web/src/api/runs.ts`
- Create: `apps/web/src/hooks/useEventStream.ts`
- Modify: `apps/web/src/pages/OpportunitiesPage.tsx`
- Modify: `apps/web/src/pages/RunDetailPage.tsx`
- Modify: `apps/web/src/components/runs/RunTimeline.tsx`
- Create: `apps/web/src/pages/PendingApprovalPage.tsx`
- Create: `apps/web/src/pages/PendingApprovalPage.test.tsx`
- Create: `apps/web/src/router.tsx`
- Create tests for each page/hook
- Modify: `apps/web/src/main.tsx`, `apps/web/src/App.tsx`, `apps/web/package.json`

- [ ] **Step 1: Write failing component tests**

```typescript
import { render, screen } from "@testing-library/react";
import { PendingApprovalPage } from "./PendingApprovalPage";

it("shows only runs awaiting approval", async () => {
  const loadPendingApprovals = async () => [
    {
      id: "run-1",
      pullRequestLabel: "octo/maestro #42",
      reviewedHeadSha: "abc123",
      warnings: [],
    },
  ];

  render(<PendingApprovalPage loadPending={loadPendingApprovals} />);
  expect(await screen.findByRole("heading", { name: /pending approvals/i })).toBeInTheDocument();
  expect(await screen.findByText("octo/maestro #42")).toBeVisible();
});
```

Create `apps/web/src/hooks/useEventStream.test.ts`:

```typescript
import { renderHook } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";

import { useEventStream } from "./useEventStream";

describe("useEventStream", () => {
  it("subscribes to the authenticated run stream and closes on unmount", () => {
    const close = vi.fn();
    const createEventSource = vi.fn(() => ({ close }));
    const { unmount } = renderHook(() => useEventStream("run-1", createEventSource));

    expect(createEventSource).toHaveBeenCalledWith(
      "/api/v1/events/stream?run_id=run-1",
    );

    unmount();
    expect(close).toHaveBeenCalledOnce();
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/web && pnpm exec vitest run src/pages/PendingApprovalPage.test.tsx
```

Expected: FAIL with module not found.

- [ ] **Step 3: Implement pages using generated API client and `useEventStream`**

`PendingApprovalPage` calls the generated `/api/v1/runs` client with
`state=awaiting_approval`, renders PR identity, reviewed head, warnings, and a
link to `/proposals/:proposalId` using the run response's non-null
`proposal_id`. `OpportunitiesPage` retains discovery
opportunities. `RunDetailPage` extends its existing stage timeline with links
to proposal editing using the same field. All external text uses
`renderSanitizedMarkdown`.

`useEventStream` accepts an optional event-source factory returning the minimal
`{close(): void}` interface; production defaults to `url => new EventSource(url)`
and tests inject the factory above.

Create `apps/web/src/api/runs.ts`:

```typescript
import { apiGet } from "./client";

export interface PendingApprovalRun {
  readonly id: string;
  readonly proposalId: string;
  readonly pullRequestLabel: string;
  readonly reviewedHeadSha: string;
  readonly warnings: readonly string[];
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null;
}

function decodePendingRun(value: unknown): PendingApprovalRun | null {
  if (!isRecord(value) || value.state !== "awaiting_approval") {
    return null;
  }

  const warnings = value.warnings;

  if (
    typeof value.id !== "string" ||
    typeof value.proposal_id !== "string" ||
    typeof value.pull_request_label !== "string" ||
    typeof value.reviewed_head_sha !== "string" ||
    !Array.isArray(warnings) ||
    !warnings.every((warning) => typeof warning === "string")
  ) {
    return null;
  }

  return {
    id: value.id,
    proposalId: value.proposal_id,
    pullRequestLabel: value.pull_request_label,
    reviewedHeadSha: value.reviewed_head_sha,
    warnings,
  };
}

export async function listPendingApprovals(): Promise<readonly PendingApprovalRun[]> {
  const response: unknown = await apiGet("/api/v1/runs", {
    query: { state: "awaiting_approval" },
  });

  if (!isRecord(response) || !Array.isArray(response.data)) {
    throw new Error("Pending approval response did not match the API contract");
  }

  const pendingRuns = response.data.map(decodePendingRun);

  if (pendingRuns.some((run) => run === null)) {
    throw new Error("Pending approval response did not match the API contract");
  }

  return pendingRuns.filter((run): run is PendingApprovalRun => run !== null);
}
```

Run `pnpm --dir apps/web add react-router-dom` so pnpm selects and locks the
latest compatible version.

Create `apps/web/src/router.tsx`:

```tsx
import { createBrowserRouter } from "react-router-dom";

import App from "./App";
import { fetchEffectivePolicy, fetchRepositories } from "./api/configuration";
import { ConfigurationPage } from "./features/configuration/ConfigurationPage";
import { FailureQueuePage } from "./pages/FailureQueuePage";
import { OnboardingPage } from "./pages/OnboardingPage";
import { OpportunitiesPage } from "./pages/OpportunitiesPage";
import { PendingApprovalPage } from "./pages/PendingApprovalPage";
import { RunDetailPage } from "./pages/RunDetailPage";
import { RunsPage } from "./pages/RunsPage";

export const router = createBrowserRouter([
  {
    path: "/",
    element: <App />,
    children: [
      { index: true, element: <OpportunitiesPage /> },
      { path: "onboarding", element: <OnboardingPage /> },
      { path: "opportunities", element: <OpportunitiesPage /> },
      {
        path: "configuration",
        element: (
          <ConfigurationPage
            loadRepositories={fetchRepositories}
            loadEffectivePolicy={fetchEffectivePolicy}
          />
        ),
      },
      { path: "runs", element: <RunsPage /> },
      { path: "runs/:runId", element: <RunDetailPage /> },
      { path: "failures", element: <FailureQueuePage /> },
      { path: "approvals", element: <PendingApprovalPage /> },
    ],
  },
]);
```

Replace `apps/web/src/main.tsx`:

```tsx
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { RouterProvider } from "react-router-dom";

import { router } from "./router";

const rootElement = document.getElementById("root");

if (rootElement === null) {
  throw new Error("Missing #root element");
}

createRoot(rootElement).render(
  <StrictMode>
    <RouterProvider router={router} />
  </StrictMode>,
);
```

Replace `apps/web/src/App.tsx`:

```tsx
import { Link, Outlet } from "react-router-dom";

function App() {
  return (
    <>
      <header>
        <h1>Maestro</h1>
        <nav aria-label="Primary">
          <Link to="/opportunities">Opportunities</Link>
          <Link to="/configuration">Configuration</Link>
          <Link to="/runs">Runs</Link>
          <Link to="/failures">Failures</Link>
          <Link to="/approvals">Pending approvals</Link>
        </nav>
      </header>
      <Outlet />
    </>
  );
}

export default App;
```

Implement `PendingApprovalPage` with an optional `loadPending` dependency that
defaults to `listPendingApprovals`. The test injects the function; the
router uses the default. Task 18 extends this router with proposal editing;
Task 19 adds audit and emergency-stop routes. This task extends the Plan 2 and
Plan 4 UI composition: it must preserve configuration and failure-queue routes
and navigation rather than replacing those screens.

- [ ] **Step 4: Run tests to verify they pass**

Run:

```bash
cd apps/web && pnpm exec vitest run src/pages/PendingApprovalPage.test.tsx src/pages/OpportunitiesPage.test.tsx src/pages/RunDetailPage.test.tsx src/hooks/useEventStream.test.ts
```

Expected: all suites passed.

- [ ] **Step 5: Commit**

```bash
git add apps/web/src/api/runs.ts apps/web/src/pages/PendingApprovalPage.tsx apps/web/src/pages/PendingApprovalPage.test.tsx apps/web/src/pages/OpportunitiesPage.tsx apps/web/src/pages/RunDetailPage.tsx apps/web/src/components/runs/RunTimeline.tsx apps/web/src/hooks/useEventStream.ts apps/web/src/router.tsx apps/web/src/main.tsx apps/web/src/App.tsx apps/web/package.json pnpm-lock.yaml apps/web/src/pages/OpportunitiesPage.test.tsx apps/web/src/pages/RunDetailPage.test.tsx apps/web/src/hooks/useEventStream.test.ts
git commit -m "$(cat <<'EOF'
feat: add opportunity dashboard and run detail views with SSE updates

EOF
)"
```

---

### Task 18: React proposal editor with partial approval and review-state confirmation

**Files:**
- Create proposal editor components and page listed in File Map
- Modify: `apps/web/src/router.tsx`
- Test: `apps/web/src/pages/ProposalEditorPage.test.tsx`

- [ ] **Step 1: Write failing editor tests**

```typescript
import { render, screen, fireEvent } from "@testing-library/react";
import { ProposalEditorPage } from "./ProposalEditorPage";

it("requires explicit review state confirmation", async () => {
  render(<ProposalEditorPage proposalId="proposal-1" />);
  fireEvent.click(await screen.findByRole("button", { name: /approve and submit/i }));
  expect(await screen.findByText(/choose final review state/i)).toBeInTheDocument();
});

it("shows stale revision conflict", async () => {
  render(<ProposalEditorPage proposalId="proposal-stale" />);
  expect(await screen.findByText(/revision conflict/i)).toBeInTheDocument();
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/web && pnpm exec vitest run src/pages/ProposalEditorPage.test.tsx
```

Expected: FAIL with module not found.

- [ ] **Step 3: Implement proposal editor**

Must display:

- PR metadata and reviewed head SHA
- grouped findings/comments with per-comment approve toggles
- revision diff between selected revisions
- `ReviewStateSelector` with `comment`, `approve`, `request_changes`
- `FinalConfirmation` modal requiring explicit confirm
- reject, request regeneration, mark-not-useful, and cancel-stale actions

API calls:

- `POST /api/v1/proposals/:id/revisions` with `expected_revision_number`
- `POST /api/v1/decisions` with `final_review_state`

Handle `409 stale_revision` by refetching proposal and showing conflict banner.
Add `/proposals/:proposalId` to `router.tsx`; use a small route component that
narrows `useParams().proposalId` and renders an error when it is absent before
passing the string to `ProposalEditorPage`.

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/web && pnpm exec vitest run src/pages/ProposalEditorPage.test.tsx
```

Expected: `2 passed`.

- [ ] **Step 5: Commit**

```bash
git add apps/web/src/pages/ProposalEditorPage.tsx apps/web/src/components/proposal apps/web/src/pages/ProposalEditorPage.test.tsx apps/web/src/router.tsx
git commit -m "$(cat <<'EOF'
feat: add proposal editor with partial approval and explicit review state

EOF
)"
```

---

### Task 19: React audit history and emergency stop views

**Files:**
- Create: `apps/web/src/pages/AuditHistoryPage.tsx`
- Create: `apps/web/src/pages/EmergencyStopPage.tsx`
- Create: `apps/web/src/components/audit/AuditChainTable.tsx`
- Create tests
- Modify: `apps/web/src/router.tsx`, `apps/web/src/App.tsx`

- [ ] **Step 1: Write failing tests**

```typescript
it("renders hash-chained audit entries", async () => {
  render(<AuditHistoryPage />);
  expect(await screen.findByRole("columnheader", { name: /entry hash/i })).toBeInTheDocument();
});

it("blocks approval actions when emergency stop enabled", async () => {
  render(<EmergencyStopPage />);
  fireEvent.click(await screen.findByRole("button", { name: /enable emergency stop/i }));
  expect(await screen.findByText(/external mutations blocked/i)).toBeInTheDocument();
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd apps/web && pnpm exec vitest run src/pages/AuditHistoryPage.test.tsx src/pages/EmergencyStopPage.test.tsx
```

Expected: FAIL with module not found.

- [ ] **Step 3: Implement pages**

`AuditHistoryPage` reads `/api/v1/audit` and shows chained hashes.
`EmergencyStopPage` reads and updates `/api/v1/settings/emergency-stop`. Add
`/audit` and `/settings/emergency-stop` routes to the existing child route list
in `router.tsx`. Extend the existing primary navigation without removing
configuration, failures, runs, opportunities, or approvals:

```tsx
<Link to="/audit">Audit history</Link>
<Link to="/settings/emergency-stop">Emergency stop</Link>
```

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd apps/web && pnpm exec vitest run src/pages/AuditHistoryPage.test.tsx src/pages/EmergencyStopPage.test.tsx
```

Expected: all suites passed.

- [ ] **Step 5: Commit**

```bash
git add apps/web/src/pages/AuditHistoryPage.tsx apps/web/src/pages/EmergencyStopPage.tsx apps/web/src/components/audit/AuditChainTable.tsx apps/web/src/pages/AuditHistoryPage.test.tsx apps/web/src/pages/EmergencyStopPage.test.tsx apps/web/src/router.tsx apps/web/src/App.tsx
git commit -m "$(cat <<'EOF'
feat: add audit history and emergency stop controls to React UI

EOF
)"
```

---

### Task 20: End-to-end approval flow verification with fake gh fixtures

**Files:**
- Modify: `apps/core/test/maestro/pipelines/effect_flow_integration_test.exs`
- Modify: `apps/core/test/maestro/effects/manager_test.exs`

- [ ] **Step 1: Add combined stale, emergency, and exactly-once integration cases**

Extend `effect_flow_integration_test.exs` with:

- changed head invalidates approval before apply
- emergency stop enabled between approval and apply blocks effect
- uncertain timeout followed by reconciliation against `review_list_with_marker.json`
- duplicate apply returns `already_applied`

- [ ] **Step 2: Run integration tests to verify they fail until wired**

Run:

```bash
cd apps/core && mix test test/maestro/pipelines/effect_flow_integration_test.exs test/maestro/effects/manager_test.exs test/maestro/effects/reconciler_test.exs
```

Expected before wiring: failing cases for stale, emergency, uncertain.

- [ ] **Step 3: Finish wiring manager, reconciler, and pipeline recovery paths**

- [ ] **Step 4: Run integration tests to verify they pass**

Run:

```bash
cd apps/core && mix test test/maestro/pipelines/effect_flow_integration_test.exs test/maestro/effects/manager_test.exs test/maestro/effects/reconciler_test.exs
```

Expected: `0 failures`.

- [ ] **Step 5: Commit**

```bash
git add apps/core/test/maestro/pipelines/effect_flow_integration_test.exs apps/core/test/maestro/effects/manager_test.exs
git commit -m "$(cat <<'EOF'
test: cover exactly-once, stale-head, emergency-stop, and uncertain reconciliation

EOF
)"
```

---

### Task 21: Plan verification gate

**Files:**
- Verify: `apps/core/lib/maestro/reviews/`, `apps/core/lib/maestro/effects/`, `apps/core/lib/maestro/follow_up/`, `apps/core/lib/maestro/audit/`
- Verify: `apps/web/src/pages/PendingApprovalPage.tsx`, `apps/web/src/pages/ProposalEditorPage.tsx`, `apps/web/src/pages/AuditHistoryPage.tsx`, `apps/web/src/pages/EmergencyStopPage.tsx`
- Modify: only a file named by a failing command; do not make unrelated cleanup changes

- [ ] **Step 1: Run Elixir tests for this plan**

```bash
just test
```

Expected: all `apps/core` tests pass, including new approval/effect/follow-up suites.

- [ ] **Step 2: Run React tests and typecheck**

```bash
just typecheck
just lint
```

Expected: generated API types compile; proposal/audit/emergency-stop pages typecheck cleanly.

- [ ] **Step 3: Run targeted web tests**

```bash
cd apps/web && pnpm exec vitest run src/pages/ProposalEditorPage.test.tsx src/pages/AuditHistoryPage.test.tsx src/pages/EmergencyStopPage.test.tsx src/lib/sanitizeMarkdown.test.ts
```

Expected: all suites passed.

- [ ] **Step 4: Manual smoke checklist**

1. Start app with fake `gh` first on `PATH`.
2. Open opportunity dashboard and confirm a run in `awaiting_approval` appears.
3. Edit proposal summary, reject one inline comment, choose `request_changes`, confirm, and approve.
4. Verify exactly one effect row in `applied` or `reconciled` state and matching audit chain.
5. Enable emergency stop and confirm a new approval cannot apply.
6. Change head fixture and confirm run becomes `stale` before apply.

- [ ] **Step 5: Commit only if smoke fixes were required**

```bash
git status --short
```

Expected: clean working tree before starting Plan 7.

---

## Acceptance Mapping

| Design acceptance criterion | Covered by |
|---|---|
| Proposal edit, partial approval, rejection, regeneration | Tasks 3, 4, 18 |
| Explicit final GitHub review state | Tasks 4, 10, 18 |
| Changed-head invalidation | Tasks 6, 10, 20 |
| Exactly one formal GitHub review | Tasks 7, 10, 20 |
| Emergency stop | Tasks 5, 10, 19, 20 |
| Decision, effect, and audit inspection | Tasks 8, 14, 19 |
| Follow-up detection | Tasks 13, 12 |
| No direct GitHub mutation outside Effect Manager | Tasks 9, 10, 14 |
