# Release Hardening and End-to-End Verification Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a self-contained macOS/Linux OTP release with hardened security checks, fake external-tool fixtures, full Playwright scan-to-effect coverage, CI release verification, and operator documentation.

**Architecture:** Extend the existing Elixir/Phoenix monolith with a supervised retention worker, complete policy-driven redaction, startup permission validation, and sandbox/capability health gates. Package React production assets with digest verification into `priv/static`, launch through a migration-aware OTP release script, and drive browser E2Es against fake `gh`, `acli`, and ACP executables prepended to `PATH`. CI builds platform artifacts and runs smoke tests without requiring Elixir or Node on the runner host after packaging.

**Tech Stack:** Elixir/OTP, Phoenix, Ecto SQLite, React/Vite, pnpm, Playwright, `just`, `mise`, ExUnit, Vitest, GitHub Actions.

## Documentation and Artifact Disposition

- **Temporary artifacts:** `docs/superpowers/plans/2026-07-09-release-hardening-e2e.md`, any scratch notes added under `docs/superpowers/` during execution.
- **Promote if validated:** `README.md` (install/start summary), `docs/operations/installation.md`, `docs/operations/startup.md`, `docs/operations/troubleshooting.md`, `docs/testing.md` (E2E and fixture usage), `justfile` command comments.
- **Delete if not durable:** intermediate brainstorm HTML under `.superpowers/`, any one-off execution checklists that duplicate promoted operator docs.

## Prerequisites

Plans 1 through 6 from [`2026-07-09-ai-review-platform-mvp-roadmap.md`](./2026-07-09-ai-review-platform-mvp-roadmap.md) MUST be complete and committed. Verify before starting:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
just format-check
just lint
just typecheck
just test
```

Expected: all commands exit `0`.

Shared contracts from the roadmap apply unchanged: domain modules under `apps/core/lib/maestro/`, API routes under `/api/v1`, root commands `just format-check`, `just lint`, `just typecheck`, `just test`, `just test-e2e`, `just build`, and conventional commit subjects per task.

## File Map

| Area | Create | Modify |
|------|--------|--------|
| Redaction | `apps/core/test/maestro/context/redaction/rules_test.exs` | `apps/core/lib/maestro/context/redaction/rules.ex`, `apps/core/lib/maestro/context/redaction/applicator.ex`, `apps/core/test/maestro/context/redaction/applicator_test.exs`, `apps/core/lib/maestro/effects/validator.ex`, `config/policies/default.yaml` |
| Retention | `apps/core/lib/maestro/retention/deletion.ex`, `apps/core/test/maestro/retention/deletion_test.exs` | `apps/core/lib/maestro/retention/policy.ex`, `apps/core/lib/maestro/retention/worker.ex`, `apps/core/test/maestro/retention/policy_test.exs`, `apps/core/test/maestro/retention/worker_test.exs`, `apps/core/lib/maestro/application.ex`, `apps/core/lib/maestro/artifacts.ex`, `apps/core/lib/maestro/audit.ex` |
| Permissions | `apps/core/lib/maestro/installation/permissions.ex`, `apps/core/test/maestro/installation/permissions_test.exs` | `apps/core/lib/maestro/runtime_paths.ex`, `apps/core/lib/maestro/installation.ex` |
| Capability/Sandbox | `apps/core/test/maestro/capabilities/health_test.exs` | `apps/core/lib/maestro/sandbox/health.ex`, `apps/core/test/maestro/sandbox/health_test.exs`, `apps/core/lib/maestro/capabilities.ex`, `apps/core/lib/maestro/ai/runtime.ex`, `apps/core/lib/maestro_web/controllers/capabilities_controller.ex`, `apps/core/lib/maestro_web/schemas/discovery_api.ex` |
| Fake executables | `apps/core/test/support/fake_executables/gh`, `apps/core/test/support/fake_executables/acli`, `apps/core/test/support/fake_executables/cursor_acp`, `apps/core/test/support/fake_executables/pi_acp`, `apps/core/test/support/fake_executables/fixtures/`, `apps/core/test/support/fake_executable_harness.ex` | `apps/core/test/test_helper.exs`, `apps/core/config/test.exs` |
| Static assets | `apps/core/lib/maestro_web/plugs/static_digest.ex`, `apps/core/test/maestro_web/plugs/static_digest_test.exs`, `apps/core/priv/static/.gitkeep` | `apps/core/lib/maestro_web/endpoint.ex`, `apps/web/vite.config.ts`, `justfile` |
| Release launcher | `apps/core/lib/maestro/release/migrate.ex`, `rel/overlays/bin/maestro-launcher`, `rel/overlays/bin/maestro-launcher.bat`, `scripts/smoke-release.sh` | `apps/core/mix.exs`, `apps/core/rel/env.sh.eex` |
| Playwright E2E | `apps/web/playwright.config.ts`, `apps/web/e2e/support/harness.ts`, `apps/web/e2e/support/fake-path.ts`, `apps/web/e2e/scan-to-effect.spec.ts`, `apps/web/e2e/restart-recovery.spec.ts`, `apps/web/e2e/stale-head.spec.ts`, `apps/web/e2e/emergency-stop.spec.ts` | `apps/web/package.json`, `justfile` |
| Packaging/CI | `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `scripts/verify-release-artifact.sh`, `scripts/package-macos.sh`, `scripts/package-linux.sh` | `justfile`, `mise.toml` |
| Operator docs | `docs/operations/installation.md`, `docs/operations/startup.md`, `docs/operations/troubleshooting.md` | `README.md`, `docs/testing.md` |

---

### Task 1: Extend the pre-analysis redaction rule catalog

**Files:**
- Modify: `apps/core/lib/maestro/context/redaction/rules.ex`
- Create: `apps/core/test/maestro/context/redaction/rules_test.exs`
- Modify: `config/policies/default.yaml`

- [ ] **Step 1: Write the failing test**

Create `apps/core/test/maestro/context/redaction/rules_test.exs`:

```elixir
defmodule Maestro.Context.Redaction.RulesTest do
  use ExUnit.Case, async: true

  alias Maestro.Context.Redaction.Rules

  test "matches known secret formats without preserving values" do
    input = "token=ghp_abcdefghijklmnopqrstuvwxyz1234567890"

    assert [%{rule: :github_token, span: {6, 40}}] = Rules.match_secret_patterns(input)
    assert Rules.redact(input, Rules.match_secret_patterns(input)) == "token=[REDACTED:github_token]"
  end

  test "matches configured private path segments" do
    policy = %{private_path_patterns: ["^internal/secret/"]}
    input = "see internal/secret/plan.md for details"

    matches = Rules.match_private_paths(input, policy)

    assert [%{rule: :private_path, span: {4, 23}}] = matches
    assert Rules.redact(input, matches) == "see [REDACTED:private_path] for details"
  end

  test "matches configured personal identifiers" do
    policy = %{personal_identifiers: ["jane.doe@example.com"]}
    input = "owner jane.doe@example.com approved"

    matches = Rules.match_personal_identifiers(input, policy)

    assert [%{rule: :personal_identifier, span: {6, 20}}] = matches
    assert Rules.redact(input, matches) == "owner [REDACTED:personal_identifier] approved"
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/context/redaction/rules_test.exs --trace`

Expected: FAIL because the extended matcher functions are undefined.

- [ ] **Step 3: Write minimal implementation**

Replace Plan 4's `match_secret_patterns/1` and `redact/2` with the expanded
versions below, add `match_private_paths/2`, and replace
`match_personal_identifiers/2` with the sorted implementation. Keep
`defaults/0` and `new!/1` unchanged:

```elixir
@extended_secret_patterns [
    {:github_token, ~r/ghp_[A-Za-z0-9]{36}/},
    {:github_oauth, ~r/gho_[A-Za-z0-9]{36}/},
    {:aws_access_key, ~r/AKIA[0-9A-Z]{16}/},
    {:jwt, ~r/eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/},
    {:bearer_token, ~r/Bearer\s+[A-Za-z0-9._-]+/i},
    {:api_key_assignment, ~r/(?i)(api[_-]?key|token|secret)\s*[:=]\s*\S+/}
]

def match_secret_patterns(text) when is_binary(text) do
    Enum.flat_map(@extended_secret_patterns, fn {rule, regex} ->
      Regex.scan(regex, text, return: :index)
      |> Enum.map(fn [{start, length}] ->
        %{rule: rule, span: {start, length}}
      end)
    end)
    |> Enum.sort_by(&elem(&1.span, 0))
end

def match_private_paths(text, %{private_path_patterns: patterns}) when is_binary(text) do
    Enum.flat_map(patterns, fn pattern ->
      content_pattern =
        pattern
        |> String.trim_leading("^")
        |> String.trim_trailing("$")

      regex = Regex.compile!(content_pattern <> "[^\\s]*")

      Regex.scan(regex, text, return: :index)
      |> Enum.map(fn [{start, length}] ->
        %{rule: :private_path, span: {start, length}}
      end)
    end)
    |> Enum.sort_by(&elem(&1.span, 0))
end

def match_personal_identifiers(text, %{personal_identifiers: identifiers}) when is_binary(text) do
    Enum.flat_map(identifiers, fn identifier ->
      case :binary.match(text, identifier) do
        {start, length} -> [%{rule: :personal_identifier, span: {start, length}}]
        :nomatch -> []
      end
    end)
    |> Enum.sort_by(&elem(&1.span, 0))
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
```

Add default policy fields to `config/policies/default.yaml`:

```yaml
redaction:
  private_path_patterns:
    - "^\\.env"
    - "^\\.env\\."
    - "^config/credentials"
    - "^internal/secret/"
    - "^secrets/"
  personal_identifiers: []
  env_file_globs:
    - ".env"
    - ".env.*"
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/context/redaction/rules_test.exs --trace`

Expected: `3 tests, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/context/redaction/rules.ex \
  apps/core/test/maestro/context/redaction/rules_test.exs \
  config/policies/default.yaml
git commit -m "feat: add policy-driven redaction rule catalog"
```

---

### Task 2: Extend redaction for batched context artifacts

**Files:**
- Modify: `apps/core/lib/maestro/context/redaction/applicator.ex`
- Modify: `apps/core/test/maestro/context/redaction/applicator_test.exs`

- [ ] **Step 1: Write the failing test**

Add this test inside the existing
`Maestro.Context.Redaction.ApplicatorTest` module from Plan 4; retain its
`apply/3` tests and aliases:

```elixir
test "redacts artifact text and records manifest without secret values" do
  policy = %{
    redaction: %{
      private_path_patterns: ["^secret/"],
      personal_identifiers: ["jane.doe@example.com"],
      env_file_globs: [".env"]
    }
  }

  artifacts = [
    %{id: "diff-1", kind: :diff, path: "README.md", content: "token ghp_abcdefghijklmnopqrstuvwxyz1234567890"},
    %{id: "file-1", kind: :file, path: ".env", content: "API_KEY=super-secret"}
  ]

  {redacted_artifacts, manifest_entries} = Applicator.apply(policy, artifacts)

  assert Enum.all?(redacted_artifacts, fn artifact ->
           not String.contains?(artifact.content, "ghp_")
         end)

  assert Enum.map(manifest_entries, & &1.rule) |> Enum.sort() ==
           [:api_key_assignment, :env_file, :github_token] |> Enum.sort()

  refute manifest_entries |> Enum.map_join("", &inspect/1) =~ "ghp_"
  refute manifest_entries |> Enum.map_join("", &inspect/1) =~ "super-secret"
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/context/redaction/applicator_test.exs --trace`

Expected: FAIL because `Applicator.apply/2` is undefined.

- [ ] **Step 3: Write minimal implementation**

Add this batch overload and private helpers to the existing
`Maestro.Context.Redaction.Applicator` module. Keep `apply/3`, which is already
used by context assembly:

```elixir
def apply(policy, artifacts) when is_list(artifacts) do
    redaction_policy = Map.get(policy, :redaction, %{})

    Enum.map_reduce(artifacts, [], fn artifact, acc ->
      {content, entries} = redact_artifact(artifact, redaction_policy)
      {Map.put(artifact, :content, content), acc ++ entries}
    end)
end

defp redact_artifact(%{path: path, content: content} = artifact, policy) do
    env_matches =
      if env_file?(path, policy),
        do: [%{rule: :env_file, span: {0, byte_size(content)}}],
        else: []

    secret_matches = Rules.match_secret_patterns(content)
    private_matches = Rules.match_private_paths(content, policy)
    personal_matches = Rules.match_personal_identifiers(content, policy)

    matches =
      (env_matches ++ secret_matches ++ private_matches ++ personal_matches)
      |> Enum.uniq_by(& &1.span)

    redacted = Rules.redact(content, matches)

    entries =
      Enum.map(matches, fn %{rule: rule, span: {start, length}} ->
        %{
          artifact_id: artifact.id,
          rule: rule,
          byte_span: {start, length},
          path: path
        }
      end)

    {redacted, entries}
end

defp env_file?(path, %{env_file_globs: globs}) do
    Enum.any?(globs, fn glob ->
      case Path.basename(path) do
        ^glob -> true
        name -> String.match?(name, glob_to_regex(glob))
      end
    end)
end

defp glob_to_regex(glob) do
    glob
    |> String.replace(".", "\\.")
    |> String.replace("*", ".*")
    |> then(&Regex.compile!("^#{&1}$"))
end
```

Add an integration assertion to the existing Plan 4 context assembly test that
the batch overload produces the same redacted content and manifest entries as
calling `apply/3` per artifact.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/context/redaction/applicator_test.exs test/maestro/context/assembler_test.exs --trace`

Expected: the existing `apply/3` tests, the new batch test, and context assembly tests all pass.

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/context/redaction/applicator.ex \
  apps/core/test/maestro/context/redaction/applicator_test.exs \
git commit -m "feat: extend context redaction coverage"
```

---

### Task 3: Effect content redaction revalidation

**Files:**
- Modify: `apps/core/lib/maestro/effects/validator.ex`
- Create: `apps/core/test/maestro/effects/validator_redaction_test.exs`

- [ ] **Step 1: Write the failing test**

Create `apps/core/test/maestro/effects/validator_redaction_test.exs`:

```elixir
defmodule Maestro.Effects.ValidatorRedactionTest do
  use Maestro.DataCase, async: true

  alias Maestro.Effects.Validator

  test "rejects approved content containing a policy-private path" do
    decision = %{final_review_state: "comment"}
    approved_content = %{
      summary: "See internal/secret/plan.md",
      inline_comments: []
    }

    context = %{
      open?: true,
      reviewed_head_sha: "abc123",
      current_head_sha: "abc123",
      changed_files: %{}
    }

    policy = %{
      redaction: %{
        private_path_patterns: ["internal/secret/[^ ]+"],
        personal_identifiers: [],
        env_file_globs: [".env", ".env.*"]
      }
    }

    assert {:error, :secret_detected} =
             Validator.validate_for_apply(decision, approved_content, context, policy)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/effects/validator_redaction_test.exs --trace`

Expected: FAIL because the Plan 6 validator does not yet reject private-path
matches in approved content.

- [ ] **Step 3: Write minimal implementation**

Extend the existing `secret_or_identifier?/2` helper in
`apps/core/lib/maestro/effects/validator.ex`:

```elixir
defp secret_or_identifier?(text, redaction) do
  Rules.match_secret_patterns(text) != [] or
    Rules.match_private_paths(text, redaction) != [] or
    Rules.match_personal_identifiers(text, redaction) != []
end
```

Keep `validate_for_apply/4` as the only public validator entry point and call it
immediately before authorization.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/effects/validator_redaction_test.exs --trace`

Expected: `1 test, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/effects/validator.ex \
  apps/core/test/maestro/effects/validator_redaction_test.exs
git commit -m "feat: block effect submission when approved content leaks secrets"
```

---

### Task 4: Retention policy and deadline assignment

**Files:**
- Modify: `apps/core/lib/maestro/retention/policy.ex`
- Modify: `apps/core/test/maestro/retention/policy_test.exs`
- Modify: `apps/core/lib/maestro/artifacts.ex`

- [ ] **Step 1: Write the failing test**

Create `apps/core/test/maestro/retention/policy_test.exs`:

```elixir
defmodule Maestro.Retention.PolicyTest do
  use ExUnit.Case, async: true

  alias Maestro.Retention.Policy

  test "assigns default deadlines from spec" do
    now = ~U[2026-07-09 12:00:00.000000Z]

    assert Policy.deadline_for(:workspace, :failed, now) ==
             {:ok, DateTime.add(now, 24 * 60 * 60, :second)}

    assert Policy.deadline_for(:raw_context, :stored, now) ==
             {:ok, DateTime.add(now, 30 * 24 * 60 * 60, :second)}

    assert Policy.deadline_for(:audit_entry, :stored, now) == :retain_indefinitely
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/retention/policy_test.exs --trace`

Expected: FAIL because artifact-class deadline functions are undefined.

- [ ] **Step 3: Write minimal implementation**

Extend `apps/core/lib/maestro/retention/policy.ex` with artifact-class
deadlines while retaining Plan 4 workspace cleanup decisions:

```elixir
defmodule Maestro.Retention.Policy do
  @moduledoc false

  @workspace_failed_seconds 24 * 60 * 60
  @raw_artifact_seconds 30 * 24 * 60 * 60

  def deadline_for(:workspace, :failed, now), do: {:ok, DateTime.add(now, @workspace_failed_seconds, :second)}
  def deadline_for(:workspace, _state, _now), do: {:ok, nil}
  def deadline_for(kind, :stored, now) when kind in [:raw_context, :diff, :prompt, :ai_output] do
    {:ok, DateTime.add(now, @raw_artifact_seconds, :second)}
  end

  def deadline_for(kind, :stored, _now)
      when kind in [:event, :proposal, :decision, :effect, :audit_entry],
      do: :retain_indefinitely

  def deadline_for(_kind, _state, _now), do: {:ok, nil}
end
```

In `apps/core/lib/maestro/artifacts.ex`, set `retention_deadline` when storing sensitive artifacts using `Maestro.Retention.Policy.deadline_for/3`.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/retention/policy_test.exs --trace`

Expected: `1 test, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/retention/policy.ex \
  apps/core/test/maestro/retention/policy_test.exs \
  apps/core/lib/maestro/artifacts.ex
git commit -m "feat: assign artifact retention deadlines from policy"
```

---

### Task 5: Retention worker and auditable deletion

**Files:**
- Create: `apps/core/lib/maestro/retention/deletion.ex`
- Modify: `apps/core/lib/maestro/retention/worker.ex`
- Create: `apps/core/test/maestro/retention/deletion_test.exs`
- Modify: `apps/core/test/maestro/retention/worker_test.exs`
- Modify: `apps/core/lib/maestro/application.ex`, `apps/core/lib/maestro/audit.ex`

- [ ] **Step 1: Write the failing test**

Create `apps/core/test/maestro/retention/deletion_test.exs`:

```elixir
defmodule Maestro.Retention.DeletionTest do
  use Maestro.DataCase, async: false

  alias Maestro.{Artifacts, Audit, Retention.Deletion}

  test "deletes expired artifact and writes audit entry without content" do
    now = DateTime.utc_now()
    past = DateTime.add(now, -60, :second)

    {:ok, reference} = Artifacts.put("application/json", "temporary")

    expiring_reference = %{
      reference
      | sensitivity: "raw_context",
        retention_deadline: past
    }

    {:ok, artifact} = Artifacts.persist_reference(expiring_reference)

    assert {:ok, %{artifact_id: ^artifact_id}} = Deletion.delete_due(now)
    assert artifact_id == artifact.id
    assert_raise File.Error, fn -> Artifacts.fetch!(artifact.content_hash) end

    assert [%{action: "retention.delete", target_id: ^artifact_id}] = Audit.list_recent(1)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/retention/deletion_test.exs --trace`

Expected: FAIL with `module Maestro.Retention.Deletion is not available`

- [ ] **Step 3: Write minimal implementation**

Create `apps/core/lib/maestro/retention/deletion.ex`:

```elixir
defmodule Maestro.Retention.Deletion do
  @moduledoc false

  import Ecto.Query

  alias Maestro.Artifacts
  alias Maestro.Artifacts.Schemas.ArtifactReference
  alias Maestro.{Audit, Repo}

  def delete_due(now) do
    due =
      from(reference in ArtifactReference,
        where:
          not is_nil(reference.retention_deadline) and
            reference.retention_deadline <= ^now,
        order_by: [asc: reference.retention_deadline]
      )
      |> Repo.all()

    Enum.reduce_while(due, {:ok, %{deleted: 0}}, fn reference, {:ok, result} ->
      case delete_reference(reference) do
        {:ok, artifact_id} ->
          {:cont, {:ok, %{deleted: result.deleted + 1, artifact_id: artifact_id}}}

        {:error, reason} ->
          {:halt, {:error, reason}}
      end
    end)
  end

  defp delete_reference(reference) do
    with :ok <- Artifacts.delete_object(reference.content_hash),
         {:ok, _entry} <- Audit.record_retention_delete(reference),
         {:ok, _reference} <- Repo.delete(reference) do
      {:ok, reference.id}
    end
  end
end
```

Extend `Maestro.Artifacts.Store` and `Maestro.Artifacts`:

```elixir
# Maestro.Artifacts.Store
def delete(root, content_hash) do
  case File.rm(object_path(root, content_hash)) do
    :ok -> :ok
    {:error, :enoent} -> :ok
    {:error, reason} -> {:error, reason}
  end
end

# Maestro.Artifacts
def delete_object(content_hash) do
  Store.delete(artifacts_root(), content_hash)
end

defp artifacts_root do
  Application.get_env(:maestro, :artifacts_dir_override, RuntimePaths.artifacts_dir())
end
```

Use `artifacts_root/0` for the existing `put/2` and `fetch!/1` functions too,
so tests and retention always address the same content store.

Extend `Maestro.Audit`:

```elixir
def record_retention_delete(reference) do
  record!(%{
    actor: "maestro:retention",
    action: "retention.delete",
    target_type: "artifact_reference",
    target_id: reference.id,
    payload: %{
      content_hash: reference.content_hash,
      media_type: reference.media_type,
      byte_size: reference.byte_size
    }
  })
end

def list_recent(limit) when is_integer(limit) and limit > 0 do
  Maestro.Audit.Entry
  |> Ecto.Query.order_by(desc: :inserted_at)
  |> Ecto.Query.limit(^limit)
  |> Maestro.Repo.all()
end
```

Extend `apps/core/lib/maestro/retention/worker.ex` so its existing sweep also
invokes auditable artifact deletion:

```elixir
defmodule Maestro.Retention.Worker do
  use GenServer

  alias Maestro.Retention.Deletion

  @interval_ms 60_000

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def sweep(now) do
    with :ok <- Maestro.Retention.delete_expired_workspaces(now),
         {:ok, _count} <- Deletion.delete_due(now) do
      :ok
    end
  end

  @impl true
  def init(_opts), do: schedule() && {:ok, %{}}

  @impl true
  def handle_info(:sweep, state) do
    _ = sweep(DateTime.utc_now())
    schedule()
    {:noreply, state}
  end

  defp schedule do
    Process.send_after(self(), :sweep, @interval_ms)
    :ok
  end
end
```

Add `Audit.record_retention_delete/1` and start `Maestro.Retention.Worker` in `apps/core/lib/maestro/application.ex`.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/retention/deletion_test.exs test/maestro/retention/worker_test.exs --trace`

Expected: all tests pass

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/retention/deletion.ex \
  apps/core/lib/maestro/retention/worker.ex \
  apps/core/test/maestro/retention/deletion_test.exs \
  apps/core/test/maestro/retention/worker_test.exs \
  apps/core/lib/maestro/application.ex \
  apps/core/lib/maestro/audit.ex
git commit -m "feat: add retention worker with auditable artifact deletion"
```

---

### Task 6: Runtime data directory permission checks

**Files:**
- Create: `apps/core/lib/maestro/installation/permissions.ex`
- Create: `apps/core/test/maestro/installation/permissions_test.exs`
- Modify: `apps/core/lib/maestro/runtime_paths.ex`, `apps/core/lib/maestro/installation.ex`

- [ ] **Step 1: Write the failing test**

Create `apps/core/test/maestro/installation/permissions_test.exs`:

```elixir
defmodule Maestro.Installation.PermissionsTest do
  use ExUnit.Case, async: true

  alias Maestro.Installation.Permissions

  test "rejects world-readable data directory" do
    path = System.tmp_dir!() |> Path.join("maestro-perms-#{System.unique_integer()}")
    File.mkdir_p!(path)
    File.chmod!(path, 0o755)

    on_exit(fn -> File.rm_rf(path) end)

    assert {:error, :insecure_permissions, %{mode: 0o755}} = Permissions.validate_data_root(path)
  end

  test "accepts owner-only directory" do
    path = System.tmp_dir!() |> Path.join("maestro-perms-#{System.unique_integer()}")
    File.mkdir_p!(path)
    File.chmod!(path, 0o700)

    on_exit(fn -> File.rm_rf(path) end)

    assert :ok = Permissions.validate_data_root(path)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/installation/permissions_test.exs --trace`

Expected: FAIL with `module Maestro.Installation.Permissions is not available`

- [ ] **Step 3: Write minimal implementation**

Create `apps/core/lib/maestro/installation/permissions.ex`:

```elixir
defmodule Maestro.Installation.Permissions do
  @moduledoc false

  def validate_data_root(path) do
    case File.stat(path) do
      {:ok, %{mode: mode}} ->
        if band(mode, 0o077) == 0 do
          :ok
        else
          {:error, :insecure_permissions, %{mode: band(mode, 0o777)}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp band(left, right), do: :erlang.band(left, right)
end
```

Call `Permissions.validate_data_root/1` from `Maestro.Installation.ensure_ready!/0` and the release launcher before migrations.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/installation/permissions_test.exs --trace`

Expected: `2 tests, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/installation/permissions.ex \
  apps/core/test/maestro/installation/permissions_test.exs \
  apps/core/lib/maestro/runtime_paths.ex \
  apps/core/lib/maestro/installation.ex
git commit -m "feat: validate owner-only data directory permissions at startup"
```

---

### Task 7: Capability health hardening

**Files:**
- Create: `apps/core/test/maestro/capabilities/health_test.exs`
- Modify: `apps/core/lib/maestro/capabilities.ex`, `apps/core/lib/maestro_web/controllers/capabilities_controller.ex`, `apps/core/lib/maestro_web/schemas/discovery_api.ex`

- [ ] **Step 1: Write the failing test**

Create `apps/core/test/maestro/capabilities/health_test.exs`:

```elixir
defmodule Maestro.Capabilities.HealthTest do
  use ExUnit.Case, async: true

  alias Maestro.Capabilities

  test "marks connector unhealthy when version is unsupported" do
    snapshot = %{
      connectors: [
        %{id: "github", healthy: false, error: :error_unsupported_version},
        %{id: "jira", healthy: true, error: nil}
      ],
      agents: [%{id: "cursor", healthy: true}],
      sandboxes: [%{id: "linux", healthy: true}]
    }

    assert %{ready: false, blockers: [:github_unhealthy]} = Capabilities.evaluate(snapshot)
  end

  test "requires at least one healthy agent profile" do
    snapshot = %{
      connectors: [
        %{id: "github", healthy: true, error: nil},
        %{id: "jira", healthy: true, error: nil}
      ],
      agents: [%{id: "cursor", healthy: false, error: :sandbox_unavailable}],
      sandboxes: [%{id: "linux", healthy: true}]
    }

    assert %{ready: false, blockers: [:no_healthy_agent]} = Capabilities.evaluate(snapshot)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/capabilities/health_test.exs --trace`

Expected: FAIL because the Plan 3 evaluator does not yet account for agent and
sandbox readiness.

- [ ] **Step 3: Write minimal implementation**

Extend `apps/core/lib/maestro/capabilities.ex`; retain the Plan 3
`snapshot/0`, connector normalization helpers, and response keys:

```elixir
# Inside the existing Maestro.Capabilities module; replace only evaluate/1.
def evaluate(%{connectors: connectors, agents: agents, sandboxes: sandboxes}) do
  connector_blockers =
    connectors
    |> Enum.reject(& &1.healthy)
    |> Enum.map(&connector_blocker/1)

  blockers =
    connector_blockers
    |> maybe_add(agents == [] or not Enum.any?(agents, & &1.healthy), :no_healthy_agent)
    |> maybe_add(sandboxes == [] or not Enum.any?(sandboxes, & &1.healthy), :no_healthy_sandbox)

  %{
    connectors: connectors,
    agents: agents,
    sandboxes: sandboxes,
    ready: blockers == [],
    blockers: blockers
  }
end

defp maybe_add(blockers, true, reason), do: [reason | blockers]
defp maybe_add(blockers, false, _reason), do: blockers
```

Update `Maestro.Capabilities.snapshot/0` to compose connector reports,
`Maestro.Capabilities.AgentHealth.list/0`, and
`Maestro.Sandbox.Health.list/0`, then pass all three arrays to `evaluate/1`.
Extend the existing OpenApiSpex response schema in place with `ready` and
`blockers`; do not add a second endpoint or response type.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/capabilities/health_test.exs --trace`

Expected: `2 tests, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/test/maestro/capabilities/health_test.exs \
  apps/core/lib/maestro/capabilities.ex \
  apps/core/lib/maestro_web/controllers/capabilities_controller.ex \
  apps/core/lib/maestro_web/schemas/discovery_api.ex
git commit -m "feat: harden capability health evaluation and API reporting"
```

---

### Task 8: Sandbox health gate

**Files:**
- Modify: `apps/core/lib/maestro/sandbox/health.ex`
- Modify: `apps/core/test/maestro/sandbox/health_test.exs`
- Modify: `apps/core/lib/maestro/ai/runtime.ex`

- [ ] **Step 1: Write the failing test**

Replace the Plan 5 health test with the expanded
`apps/core/test/maestro/sandbox/health_test.exs`:

```elixir
defmodule Maestro.Sandbox.HealthTest do
  use ExUnit.Case, async: true

  alias Maestro.Sandbox.Health

  test "fails closed when a launcher is unavailable" do
    assert {:error, :sandbox_unavailable} = Health.check(%{available?: false})
  end

  test "accepts an available launcher" do
    assert :ok = Health.check(%{available?: true})
  end

  test "darwin profile requires sandbox profile support" do
    assert {:error, :sandbox_unavailable} =
             Health.check_profile(:darwin, %{sandbox_available?: false})
  end

  test "linux profile requires bubblewrap" do
    assert {:error, :sandbox_unavailable} =
             Health.check_profile(:linux, %{bubblewrap_available?: false})
  end

  test "healthy when platform sandbox is available" do
    assert :ok = Health.check_profile(:linux, %{bubblewrap_available?: true})
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/sandbox/health_test.exs --trace`

Expected: FAIL because `Maestro.Sandbox.Health.check_profile/2` is undefined.

- [ ] **Step 3: Write minimal implementation**

Extend the Plan 5 `Maestro.Sandbox.Health` module with executable probes:

```elixir
defmodule Maestro.Sandbox.Health do
  @moduledoc false

  def check(%{available?: true}), do: :ok
  def check(%{available?: false}), do: {:error, :sandbox_unavailable}

  def list do
    [platform_report()]
  end

  def check_profile(:darwin, %{sandbox_available?: true}), do: :ok
  def check_profile(:darwin, %{sandbox_available?: false}), do: {:error, :sandbox_unavailable}

  def check_profile(:linux, %{bubblewrap_available?: true}), do: :ok
  def check_profile(:linux, %{bubblewrap_available?: false}), do: {:error, :sandbox_unavailable}

  def check_profile(platform, _env), do: {:error, {:unsupported_platform, platform}}

  defp platform_report do
    case :os.type() do
      {:unix, :darwin} ->
        health_report("darwin", check_profile(:darwin, %{
          sandbox_available?: not is_nil(System.find_executable("sandbox-exec"))
        }))

      {:unix, :linux} ->
        health_report("linux", check_profile(:linux, %{
          bubblewrap_available?: not is_nil(System.find_executable("bwrap"))
        }))

      platform ->
        health_report(inspect(platform), {:error, :unsupported_platform})
    end
  end

  defp health_report(id, :ok), do: %{id: id, healthy: true, error: nil}
  defp health_report(id, {:error, reason}), do: %{id: id, healthy: false, error: reason}
end
```

Call `Health.check_profile/2` during agent profile startup in `Maestro.AI.Runtime`; mark profile unhealthy and block review execution when sandbox is unavailable. No silent unsandboxed fallback.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/sandbox/health_test.exs --trace`

Expected: `5 tests, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/sandbox/health.ex \
  apps/core/test/maestro/sandbox/health_test.exs \
  apps/core/lib/maestro/ai/runtime.ex
git commit -m "feat: block analyzer execution when sandbox health checks fail"
```

---

### Task 9: Fake `gh` executable fixture

**Files:**
- Move: `apps/core/test/support/fakes/gh` to `apps/core/test/support/fake_executables/gh`
- Move: `apps/core/test/support/fixtures/github/*.json` to `apps/core/test/support/fake_executables/fixtures/gh/`
- Move: `apps/core/test/support/fixtures/gh/*.json` to `apps/core/test/support/fake_executables/fixtures/gh/`
- Create: `apps/core/test/support/fake_executable_harness.ex`
- Modify: `apps/core/test/test_helper.exs`
- Modify: `apps/core/test/maestro/connectors/runner_test.exs`
- Modify: `apps/core/test/maestro/connectors/capability_test.exs`
- Modify: `apps/core/test/maestro/connectors/github/gh_source_control_connector_test.exs`
- Modify: `apps/core/test/maestro/connectors/github/gh_review_effect_connector_test.exs`
- Delete: `apps/core/test/support/fake_gh_review_effect.ex`

- [ ] **Step 1: Write the failing contract test**

Add to the existing
`apps/core/test/maestro/connectors/github/gh_source_control_connector_test.exs`:

```elixir
test "uses consolidated fake gh executable" do
  fake_gh = Path.expand("../../../support/fake_executables/gh", __DIR__)
  Application.put_env(:maestro, :connector_executables, %{gh: fake_gh, acli: "acli"})

  assert {:ok, prs} = GhSourceControlConnector.list_open_pull_requests("owner", "repo")
  assert [%{number: 42}] = prs
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/connectors/github/gh_source_control_connector_test.exs --trace`

Expected: FAIL because fake `gh` is missing or not on `PATH`

- [ ] **Step 3: Write minimal implementation**

Move the Plan 3 executable into
`apps/core/test/support/fake_executables/gh`, then replace it with this combined
read/effect fixture:

```bash
#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
case "$*" in
  "pr list"*)
    cat "$ROOT/fixtures/gh/pr_list.json"
    ;;
  "api graphql"*)
    cat "$ROOT/fixtures/gh/pr_list.json"
    ;;
  "pr view"*)
    cat "$ROOT/fixtures/gh/pr_view.json"
    ;;
  api\ *pulls/42/files*)
    cat "$ROOT/fixtures/gh/pr_files.json"
    ;;
  api\ *pulls/42/reviews*--method\ POST*)
    cat "$ROOT/fixtures/gh/review_submit_success.json"
    ;;
  api\ *pulls/42/reviews*)
    cat "$ROOT/fixtures/gh/pr_reviews.json"
    ;;
  api\ *pulls/42/comments*)
    cat "$ROOT/fixtures/gh/pr_comments.json"
    ;;
  api\ *pulls/42)
    cat "$ROOT/fixtures/gh/pr_view_api.json"
    ;;
  "pr checks"*)
    cat "$ROOT/fixtures/gh/pr_checks.json"
    ;;
  "auth status"*)
    printf '%s\n' '{"authenticated":true}'
    ;;
  "--version")
    echo "gh version 2.55.0"
    ;;
  --sleep\ *)
    sleep "${2:-1}"
    ;;
  "--big-output")
    python3 - <<'PY'
print("x" * 5000)
PY
    ;;
  *)
    echo "unsupported fake gh invocation: $*" >&2
    exit 1
    ;;
esac
```

Create `apps/core/test/support/fake_executable_harness.ex`:

```elixir
defmodule FakeExecutableHarness do
  def new! do
    root = Path.expand("support/fake_executables", __DIR__)
    %{bin_dir: root}
  end

  def env(%{bin_dir: bin_dir}) do
    [Path.expand(bin_dir), System.get_env("PATH", "")] |> Enum.join(":")
    |> then(&[{"PATH", &1}])
  end
end
```

Add fixture JSON files and `chmod +x` in test setup.
Update the Plan 3 `@fake_gh` constants in runner, capability, and GitHub adapter
tests from `support/fakes/gh` to `support/fake_executables/gh`.
Update the Plan 6 review-effect connector test to use the same consolidated
executable and its moved fixture root, then delete
`test/support/fake_gh_review_effect.ex`.

- [ ] **Step 4: Run test to verify it passes**

Run: `chmod +x apps/core/test/support/fake_executables/gh && cd apps/core && mix test test/maestro/connectors/github/gh_source_control_connector_test.exs --trace`

Expected: tests including fake harness example pass

- [ ] **Step 5: Commit**

```bash
git add apps/core/test/support/fake_executables/gh \
  apps/core/test/support/fake_executables/fixtures/gh/ \
  apps/core/test/support/fake_executable_harness.ex \
  apps/core/test/support/fake_gh_review_effect.ex \
  apps/core/test/test_helper.exs \
  apps/core/test/maestro/connectors/runner_test.exs \
  apps/core/test/maestro/connectors/capability_test.exs \
  apps/core/test/maestro/connectors/github/gh_review_effect_connector_test.exs \
  apps/core/test/maestro/connectors/github/gh_source_control_connector_test.exs
git commit -m "test: add fake gh executable harness and contract fixtures"
```

---

### Task 10: Fake `acli` and ACP executable fixtures

**Files:**
- Move: `apps/core/test/support/fakes/acli` to `apps/core/test/support/fake_executables/acli`
- Create: `apps/core/test/support/fake_executables/cursor_acp`
- Create: `apps/core/test/support/fake_executables/pi_acp`
- Create: `apps/core/test/support/fake_executables/fixtures/acli/work_item.json`
- Create: `apps/core/test/support/fake_executables/fixtures/acp/cursor_init.jsonl`
- Create: `apps/core/test/support/fake_executables/fixtures/acp/pi_init.jsonl`
- Create: `apps/core/test/support/fake_executables/fixtures/acp/findings_{correctness,security,tests,maintainability,architecture}.json`
- Create: `apps/core/test/support/fake_executables/fixtures/acp/synthesis_draft.json`
- Modify: `apps/core/test/support/fake_executable_harness.ex`
- Modify: `apps/core/test/maestro/connectors/capability_test.exs`
- Modify: `apps/core/test/maestro/connectors/jira/acli_work_item_connector_test.exs`

- [ ] **Step 1: Write the failing contract tests**

Add tests in:

- `apps/core/test/maestro/connectors/jira/acli_work_item_connector_test.exs`
- `apps/core/test/maestro/ai/acp/session_test.exs`

Each test prepends harness `PATH` and expects machine-readable fixture output.

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd apps/core && mix test test/maestro/connectors/jira/acli_work_item_connector_test.exs test/maestro/ai/acp/session_test.exs --trace`

Expected: FAIL because `acli`, `cursor_acp`, or `pi_acp` are missing

- [ ] **Step 3: Write minimal implementation**

Move the Plan 3 `acli` fixture into
`apps/core/test/support/fake_executables/acli`, then extend its command matrix:

```bash
#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
case "$*" in
  "jira workitem view"*)
    cat "$ROOT/fixtures/acli/work_item.json"
    ;;
  "auth status"*)
    printf '%s\n' '{"authenticated":true}'
    ;;
  "--version")
    echo "acli version 1.2.3"
    ;;
  *)
    echo "unsupported fake acli invocation: $*" >&2
    exit 1
    ;;
esac
```

Create `apps/core/test/support/fake_executables/cursor_acp`, then copy the same
file to `pi_acp`:

```python
#!/usr/bin/env python3
import json
import os
import sys

FIXTURE_ROOT = os.path.join(os.path.dirname(__file__), "fixtures", "acp")


def prompt_fixture(params: dict[str, object]) -> str:
    prompt = json.dumps(params).lower()
    fixture_names = (
        "security",
        "tests",
        "maintainability",
        "architecture",
        "correctness",
    )

    for fixture_name in fixture_names:
        if fixture_name in prompt:
            path = os.path.join(FIXTURE_ROOT, f"findings_{fixture_name}.json")
            with open(path, encoding="utf-8") as fixture:
                return fixture.read()

    path = os.path.join(FIXTURE_ROOT, "synthesis_draft.json")
    with open(path, encoding="utf-8") as fixture:
        return fixture.read()


def response_for(request: dict[str, object]) -> dict[str, object] | None:
    request_id = request.get("id")
    method = request.get("method")

    if request_id is None:
        return None
    if method == "initialize":
        return {"jsonrpc": "2.0", "id": request_id, "result": {"protocolVersion": 1}}
    if method == "session/new":
        return {"jsonrpc": "2.0", "id": request_id, "result": {"sessionId": "fixture-session"}}
    if method == "session/prompt":
        params = request.get("params")
        prompt_params = params if isinstance(params, dict) else {}
        return {
            "jsonrpc": "2.0",
            "id": request_id,
            "result": {
                "stopReason": "end_turn",
                "text": prompt_fixture(prompt_params),
            },
        }

    return {
        "jsonrpc": "2.0",
        "id": request_id,
        "error": {"code": -32601, "message": "Method not found"},
    }


for input_line in sys.stdin:
    request = json.loads(input_line)
    response = response_for(request)

    if response is not None:
        print(json.dumps(response), flush=True)
```

Run:

```bash
cp apps/core/test/support/fake_executables/cursor_acp \
  apps/core/test/support/fake_executables/pi_acp
```

Extend `FakeExecutableHarness.env/1` by appending:

```elixir
[
  {"MAESTRO_AGENT_CURSOR_BIN", Path.join(bin_dir, "cursor_acp")},
  {"MAESTRO_AGENT_PI_BIN", Path.join(bin_dir, "pi_acp")}
]
```

Update the Plan 3 `@fake_acli` constants in the capability and Jira adapter
tests from `support/fakes/acli` to `support/fake_executables/acli`.

- [ ] **Step 4: Run tests to verify they pass**

Run: `chmod +x apps/core/test/support/fake_executables/{acli,cursor_acp,pi_acp} && cd apps/core && mix test test/maestro/connectors/jira/acli_work_item_connector_test.exs test/maestro/ai/acp/session_test.exs --trace`

Expected: all contract tests pass

- [ ] **Step 5: Commit**

```bash
git add apps/core/test/support/fake_executables/acli \
  apps/core/test/support/fake_executables/cursor_acp \
  apps/core/test/support/fake_executables/pi_acp \
  apps/core/test/support/fake_executables/fixtures/acli/ \
  apps/core/test/support/fake_executables/fixtures/acp/ \
  apps/core/test/support/fake_executable_harness.ex \
  apps/core/test/maestro/connectors/capability_test.exs \
  apps/core/test/maestro/connectors/jira/acli_work_item_connector_test.exs \
  apps/core/test/maestro/ai/acp/session_test.exs
git commit -m "test: add fake acli and ACP executable fixtures"
```

---

### Task 11: Production React asset digest and static fallback

**Files:**
- Create: `apps/core/lib/maestro_web/plugs/static_digest.ex`
- Create: `apps/core/test/maestro_web/plugs/static_digest_test.exs`
- Modify: `apps/core/lib/maestro_web/endpoint.ex`, `apps/web/vite.config.ts`, `justfile`

- [ ] **Step 1: Write the failing test**

Create `apps/core/test/maestro_web/plugs/static_digest_test.exs`:

```elixir
defmodule MaestroWeb.Plugs.StaticDigestTest do
  use ExUnit.Case, async: true

  alias MaestroWeb.Plugs.StaticDigest

  test "serves digested asset and falls back to index.html for client routes" do
    manifest = %{"assets/index.js" => "assets/index-abc123.js"}

    assert StaticDigest.asset_path(manifest, "assets/index.js") == "assets/index-abc123.js"
    assert StaticDigest.fallback_path() == "index.html"
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro_web/plugs/static_digest_test.exs --trace`

Expected: FAIL with `module MaestroWeb.Plugs.StaticDigest is not available`

- [ ] **Step 3: Write minimal implementation**

Create `apps/core/lib/maestro_web/plugs/static_digest.ex`:

```elixir
defmodule MaestroWeb.Plugs.StaticDigest do
  @moduledoc false

  def asset_path(manifest, logical_path), do: Map.get(manifest, logical_path, logical_path)
  def fallback_path, do: "index.html"

  def load_manifest do
    path = Application.app_dir(:maestro, "priv/static/manifest.json")

    case File.read(path) do
      {:ok, body} -> Jason.decode!(body)
      {:error, :enoent} -> %{}
    end
  end
end
```

Update `apps/web/vite.config.ts` build output to write `apps/core/priv/static/manifest.json` mapping logical to digested filenames. Update `justfile` `build` recipe:

```make
build-web:
    pnpm --dir apps/web build
    rsync -a apps/web/dist/ apps/core/priv/static/
```

Wire `StaticDigest.load_manifest/0` into `Endpoint` static handling with SPA fallback to `index.html` for non-API GET requests.

- [ ] **Step 4: Run test to verify it passes**

Run: `just build && cd apps/core && mix test test/maestro_web/plugs/static_digest_test.exs --trace`

Expected: `1 test, 0 failures` and `apps/core/priv/static/manifest.json` exists after build

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro_web/plugs/static_digest.ex \
  apps/core/test/maestro_web/plugs/static_digest_test.exs \
  apps/core/lib/maestro_web/endpoint.ex \
  apps/web/vite.config.ts \
  justfile
git commit -m "feat: serve digested React assets with SPA static fallback"
```

---

### Task 12: OTP release migration launcher and one-command startup

**Files:**
- Create: `apps/core/lib/maestro/release/migrate.ex`
- Create: `rel/overlays/bin/maestro-launcher`
- Create: `scripts/smoke-release.sh`
- Modify: `apps/core/mix.exs`, `apps/core/rel/env.sh.eex`, `justfile`

- [ ] **Step 1: Write the failing release test**

Create `apps/core/test/maestro/release/migrate_test.exs`:

```elixir
defmodule Maestro.Release.MigrateTest do
  use ExUnit.Case, async: false

  alias Maestro.Release.Migrate

  test "runs all up migrations idempotently" do
    assert :ok = Migrate.run()
    assert :ok = Migrate.run()
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/release/migrate_test.exs --trace`

Expected: FAIL with `module Maestro.Release.Migrate is not available`

- [ ] **Step 3: Write minimal implementation**

Create `apps/core/lib/maestro/release/migrate.ex`:

```elixir
defmodule Maestro.Release.Migrate do
  @moduledoc false

  def run do
    for repo <- Application.fetch_env!(:maestro, :ecto_repos) do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end

    :ok
  end
end
```

Create `rel/overlays/bin/maestro-launcher`; the generated OTP command remains
`bin/maestro`, so the wrapper never invokes itself:

```bash
#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export RELEASE_ROOT="$ROOT"
export RELEASE_NAME="maestro"

if [[ -z "${MAESTRO_DATA_DIR:-}" ]]; then
  case "$(uname -s)" in
    Darwin)
      MAESTRO_DATA_DIR="${HOME:?HOME is required}/Library/Application Support/Maestro"
      ;;
    Linux)
      MAESTRO_DATA_DIR="${XDG_DATA_HOME:-${HOME:?HOME is required}/.local/share}/maestro"
      ;;
    *)
      echo "unsupported platform: $(uname -s)" >&2
      exit 64
      ;;
  esac
  export MAESTRO_DATA_DIR
fi

if [[ ! -d "$MAESTRO_DATA_DIR" ]]; then
  umask 077
  mkdir -p "$MAESTRO_DATA_DIR"
fi

"$ROOT/bin/maestro" eval \
  'case Maestro.Installation.Permissions.validate_data_root(System.fetch_env!("MAESTRO_DATA_DIR")) do :ok -> :ok; error -> raise "unsafe data directory: #{inspect(error)}" end'
"$ROOT/bin/maestro" eval "Maestro.Release.Migrate.run()"
"$ROOT/bin/maestro" eval "Maestro.Installation.ensure_ready!()"
exec "$ROOT/bin/maestro" start
```

Create `scripts/smoke-release.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DATA_DIR="$(mktemp -d)"
LOG_FILE="$DATA_DIR/maestro.log"
trap '[[ -n "${MAESTRO_PID:-}" ]] && kill "${MAESTRO_PID:-}" 2>/dev/null || true; rm -rf "$DATA_DIR"' EXIT
chmod 0700 "$DATA_DIR"

(
  cd "$ROOT/apps/core"
  MIX_ENV=prod mix release --overwrite
)

MAESTRO_DATA_DIR="$DATA_DIR" \
PHX_SERVER=true \
PORT=4000 \
"$ROOT/apps/core/_build/prod/rel/maestro/bin/maestro-launcher" >"$LOG_FILE" 2>&1 &
MAESTRO_PID=$!

for _attempt in $(seq 1 60); do
  if curl --fail --silent "http://127.0.0.1:4000/api/v1/health" >/dev/null; then
    echo "health ok"
    exit 0
  fi
  sleep 1
done

echo "release did not become healthy; log: $LOG_FILE" >&2
exit 1
```

Add `just start-release` recipe that builds then executes `scripts/smoke-release.sh`.

- [ ] **Step 4: Run test and smoke script**

Run: `just build && just start-release`

Expected: launcher prints local URL, migrations applied, `/api/v1/health` returns `200` with `{"status":"ok"}`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/release/migrate.ex \
  apps/core/test/maestro/release/migrate_test.exs \
  rel/overlays/bin/maestro-launcher \
  scripts/smoke-release.sh \
  apps/core/mix.exs \
  apps/core/rel/env.sh.eex \
  justfile
git commit -m "feat: add migration-aware OTP launcher and one-command startup"
```

---

### Task 13: Playwright harness and full scan-to-effect flow

**Files:**
- Create: `apps/web/playwright.config.ts`
- Create: `apps/web/e2e/support/harness.ts`
- Create: `apps/web/e2e/support/fake-path.ts`
- Create: `apps/web/e2e/scan-to-effect.spec.ts`
- Modify: `apps/web/package.json`, `justfile`

- [ ] **Step 1: Write the failing E2E test**

Create `apps/web/e2e/scan-to-effect.spec.ts`:

```typescript
import { test, expect } from "@playwright/test";
import { startPackagedMaestro } from "./support/harness";

test("manual scan through formal review effect", async ({ page }) => {
  const app = await startPackagedMaestro();

  try {
    await page.goto(app.bootstrapUrl);

    await page.getByRole("button", { name: "Add repository" }).click();
    await page.getByLabel("Owner").fill("acme");
    await page.getByLabel("Name").fill("widget");
    await page.getByRole("button", { name: "Save repository" }).click();

    await page.getByRole("button", { name: "Run scan now" }).click();
    await expect(page.getByText("PR #42")).toBeVisible();
    await page.getByRole("button", { name: "Start review" }).click();

    await expect(page.getByText("Jira PROJ-123")).toBeVisible();
    await expect(page.getByText("Analyzers complete")).toBeVisible({ timeout: 120_000 });

    await page.getByLabel("Proposal summary").fill("Edited summary for formal review");
    await page.getByRole("checkbox", { name: "Include comment on README.md:10" }).uncheck();
    await page.getByLabel("Final review state").selectOption("comment");
    await page.getByRole("button", { name: "Approve and submit" }).click();

    await expect(page.getByText("Effect applied")).toBeVisible();
    await expect(page.getByText("Audit history")).toBeVisible();

    const effects = await app.api.get("/api/v1/effects");
    expect(effects.data).toHaveLength(1);
  } finally {
    await app.stop();
  }
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `just test-e2e -- apps/web/e2e/scan-to-effect.spec.ts`

Expected: FAIL because Playwright harness or packaged app startup is missing

- [ ] **Step 3: Write minimal implementation**

Create `apps/web/e2e/support/harness.ts` to:

1. run `just build`, then `(cd apps/core && MIX_ENV=prod mix release --overwrite)`;
2. create isolated temp data dir with mode `0700`;
3. prepend fake executable bin dir from `apps/core/test/support/fake_executables` to `PATH`;
4. spawn `apps/core/_build/prod/rel/maestro/bin/maestro-launcher`;
5. fetch bootstrap token from stdout and expose `bootstrapUrl` and small HTTP helper.

Add `just test-e2e` recipe:

```make
test-e2e:
    pnpm --dir apps/web exec playwright test
```

Add Playwright dev dependency in `apps/web/package.json` using the version already recorded in `pnpm-lock.yaml` after `pnpm --dir apps/web add -D @playwright/test`.

- [ ] **Step 4: Run test to verify it passes**

Run: `just test-e2e -- apps/web/e2e/scan-to-effect.spec.ts`

Expected: `1 passed`

- [ ] **Step 5: Commit**

```bash
git add apps/web/playwright.config.ts \
  apps/web/e2e/support/harness.ts \
  apps/web/e2e/support/fake-path.ts \
  apps/web/e2e/scan-to-effect.spec.ts \
  apps/web/package.json \
  pnpm-lock.yaml \
  justfile
git commit -m "test: add Playwright scan-to-effect end-to-end flow"
```

---

### Task 14: Restart, stale-head, and emergency-stop E2Es

**Files:**
- Create: `apps/web/e2e/restart-recovery.spec.ts`
- Create: `apps/web/e2e/stale-head.spec.ts`
- Create: `apps/web/e2e/emergency-stop.spec.ts`
- Modify: `apps/core/test/support/fake_executables/gh`

- [ ] **Step 1: Write the failing tests**

Create:

- `restart-recovery.spec.ts` — stop packaged app during `Analyzers running`, restart, expect run resumes and completes.
- `stale-head.spec.ts` — fake `gh` returns new head before effect apply, expect approval invalidated with stale state.
- `emergency-stop.spec.ts` — enable emergency stop before submit, expect zero effects and UI blocker.

- [ ] **Step 2: Run tests to verify they fail**

Run: `just test-e2e -- apps/web/e2e/restart-recovery.spec.ts apps/web/e2e/stale-head.spec.ts apps/web/e2e/emergency-stop.spec.ts`

Expected: FAIL because fake `gh` cannot yet vary head revision or emergency-stop path is incomplete

- [ ] **Step 3: Write minimal implementation**

Extend fake `gh` to read control files from `MAESTRO_FAKE_GH_STATE` for mutable head SHA and open/closed state between invocations. Implement restart helper in `harness.ts` that sends `SIGTERM`, waits for lease expiry, and relaunches against the same data dir.

- [ ] **Step 4: Run tests to verify they pass**

Run: `just test-e2e -- apps/web/e2e/restart-recovery.spec.ts apps/web/e2e/stale-head.spec.ts apps/web/e2e/emergency-stop.spec.ts`

Expected: `3 passed`

- [ ] **Step 5: Commit**

```bash
git add apps/web/e2e/restart-recovery.spec.ts \
  apps/web/e2e/stale-head.spec.ts \
  apps/web/e2e/emergency-stop.spec.ts \
  apps/core/test/support/fake_executables/gh \
  apps/web/e2e/support/harness.ts
git commit -m "test: cover restart, stale-head, and emergency-stop end-to-end flows"
```

---

### Task 15: macOS and Linux packaging scripts with sandbox smoke tests

**Files:**
- Create: `scripts/package-macos.sh`
- Create: `scripts/package-linux.sh`
- Modify: `scripts/smoke-release.sh`, `justfile`, `mise.toml`

- [ ] **Step 1: Write the failing packaging test hook**

Add `apps/core/test/release/packaging_test.exs`:

```elixir
defmodule Maestro.Release.PackagingTest do
  use ExUnit.Case, async: false, tags: [:packaging]

  @tag :packaging
  test "smoke script reports healthy release" do
    {output, 0} = System.cmd("bash", ["scripts/smoke-release.sh"], cd: Path.expand("../../../..", __DIR__))
    assert output =~ "health ok"
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test --only packaging test/release/packaging_test.exs --trace`

Expected: FAIL because packaging scripts or smoke-release are incomplete

- [ ] **Step 3: Write minimal implementation**

Create `scripts/package-macos.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCH="$(uname -m)"
ARTIFACT="$ROOT/dist/maestro-macos-$ARCH.tar.gz"

/usr/bin/sandbox-exec -p '(version 1)(allow default)' /usr/bin/true
(cd "$ROOT" && just build)
(cd "$ROOT/apps/core" && MIX_ENV=prod mix release --overwrite)
mkdir -p "$ROOT/dist"
tar -C "$ROOT/apps/core/_build/prod/rel" -czf "$ARTIFACT" maestro
bash "$ROOT/scripts/verify-release-artifact.sh" "$ARTIFACT"
bash "$ROOT/scripts/smoke-release.sh"
echo "$ARTIFACT"
```

Create `scripts/package-linux.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCH="$(uname -m)"
ARTIFACT="$ROOT/dist/maestro-linux-$ARCH.tar.gz"

bwrap --version >/dev/null
(cd "$ROOT" && just build)
(cd "$ROOT/apps/core" && MIX_ENV=prod mix release --overwrite)
mkdir -p "$ROOT/dist"
tar -C "$ROOT/apps/core/_build/prod/rel" -czf "$ARTIFACT" maestro
bash "$ROOT/scripts/verify-release-artifact.sh" "$ARTIFACT"
bash "$ROOT/scripts/smoke-release.sh"
echo "$ARTIFACT"
```

- [ ] **Step 4: Run packaging smoke**

Run:

```bash
case "$(uname -s)" in
  Darwin) bash scripts/package-macos.sh ;;
  Linux) bash scripts/package-linux.sh ;;
  *) echo "unsupported packaging platform" >&2; exit 64 ;;
esac
```

Expected: creates `dist/maestro-*.tar.gz` and smoke output contains `health ok`

- [ ] **Step 5: Commit**

```bash
git add scripts/package-macos.sh \
  scripts/package-linux.sh \
  scripts/smoke-release.sh \
  apps/core/test/release/packaging_test.exs \
  justfile \
  mise.toml
git commit -m "build: add macOS and Linux release packaging with sandbox smoke tests"
```

---

### Task 16: CI workflows and release artifact verification

**Files:**
- Create: `.github/workflows/ci.yml`
- Create: `.github/workflows/release.yml`
- Create: `scripts/verify-release-artifact.sh`
- Modify: `justfile`

- [ ] **Step 1: Write the failing local verifier check**

Create `scripts/verify-release-artifact.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARTIFACT="${1:?artifact path required}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
tar -xzf "$ARTIFACT" -C "$TMP"
test -x "$TMP/maestro/bin/maestro"
test -x "$TMP/maestro/bin/maestro-launcher"
STATIC_INDEX=("$TMP"/maestro/lib/maestro-*/priv/static/index.html)
test -f "${STATIC_INDEX[0]}"
MAESTRO_DATA_DIR="$TMP/data" PATH="$ROOT/apps/core/test/support/fake_executables:$PATH" \
  "$TMP/maestro/bin/maestro" eval 'IO.puts("ok")'
echo "artifact verified"
```

Run locally against a nonexistent artifact to confirm failure path.

- [ ] **Step 2: Run verifier to verify it fails**

Run: `bash scripts/verify-release-artifact.sh dist/does-not-exist.tar.gz`

Expected: exit non-zero with `artifact path required` or file-not-found error

- [ ] **Step 3: Write minimal implementation**

Create `.github/workflows/ci.yml`:

```yaml
name: ci
on: [push, pull_request]
jobs:
  verify:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: jdx/mise-action@v2
      - run: mise install
      - run: just format-check
      - run: just lint
      - run: just typecheck
      - run: just test
      - run: just build
      - run: bash scripts/package-linux.sh
      - run: bash scripts/verify-release-artifact.sh "dist/maestro-linux-$(uname -m).tar.gz"
```

Create `.github/workflows/release.yml` triggered on `v*` tags to build macOS and Linux artifacts and upload release assets after `verify-release-artifact.sh` succeeds on each.

- [ ] **Step 4: Run local CI equivalent**

Run: `just format-check && just lint && just typecheck && just test && just build && bash scripts/package-linux.sh && bash scripts/verify-release-artifact.sh "dist/maestro-linux-$(uname -m).tar.gz"`

Expected: all commands exit `0` and final line is `artifact verified`

- [ ] **Step 5: Commit**

```bash
git add .github/workflows/ci.yml \
  .github/workflows/release.yml \
  scripts/verify-release-artifact.sh \
  justfile
git commit -m "build: add CI and release artifact verification workflows"
```

---

### Task 17: Operator documentation

**Files:**
- Create: `docs/operations/installation.md`
- Create: `docs/operations/startup.md`
- Create: `docs/operations/troubleshooting.md`
- Modify: `README.md`, `docs/testing.md`

- [ ] **Step 1: Write the failing doc check**

Add `apps/core/test/docs/operator_docs_test.exs`:

```elixir
defmodule Maestro.Docs.OperatorDocsTest do
  use ExUnit.Case, async: true

  @required_sections [
    {"docs/operations/installation.md", "Prerequisites"},
    {"docs/operations/startup.md", "One-command startup"},
    {"docs/operations/troubleshooting.md", "Emergency stop"}
  ]

  test "operator docs include required sections" do
    for {path, heading} <- @required_sections do
      content = File.read!(Path.expand("../../../../#{path}", __DIR__))
      assert content =~ heading
    end
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/docs/operator_docs_test.exs --trace`

Expected: FAIL because operator docs do not exist

- [ ] **Step 3: Write minimal documentation**

Create:

- `docs/operations/installation.md` — supported macOS/Linux versions, artifact install, data directory permissions, required `gh`/`acli`/ACP auth, no Node/Elixir runtime requirement.
- `docs/operations/startup.md` — `maestro` launcher steps: data dir, permission validation, migrations, capability checks, loopback URL, bootstrap token.
- `docs/operations/troubleshooting.md` — capability blockers, sandbox unavailable, stale-head, emergency stop, retention cleanup, log locations.

Update `README.md` with links to these docs and `docs/testing.md` with Playwright and fake executable instructions.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/docs/operator_docs_test.exs --trace`

Expected: `1 test, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add docs/operations/installation.md \
  docs/operations/startup.md \
  docs/operations/troubleshooting.md \
  README.md \
  docs/testing.md \
  apps/core/test/docs/operator_docs_test.exs
git commit -m "docs: add operator installation, startup, and troubleshooting guides"
```

---

## Final Verification

Run the full release-hardening gate:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
just format-check
just lint
just typecheck
just test
just build
just test-e2e
bash scripts/package-$(uname | tr '[:upper:]' '[:lower:]').sh
bash scripts/verify-release-artifact.sh dist/maestro-$(uname | tr '[:upper:]' '[:lower:]')-$(uname -m).tar.gz
```

Expected:

- all `just` commands exit `0`;
- Playwright reports full happy-path plus restart, stale-head, and emergency-stop suites passed;
- packaging produces a tarball under `dist/`;
- verifier prints `artifact verified`;
- operator docs test passes;
- working tree clean after task commits.

This plan completes roadmap item 7 and design acceptance criteria 1, 13–16.
