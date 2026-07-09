# CLI Connectors and Event Discovery Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add safe CLI subprocess execution, read-only `gh` and `acli` adapters, immutable normalized pull-request events with idempotency, manual and scheduled discovery, Jira-key extraction/ranking, and review-opportunity APIs/UI—without any mutating connector capabilities.

**Architecture:** External tools are invoked only through a typed `CommandSpec`/`CommandResult` runner that spawns argument vectors via `Port` (never shell strings), with sanitized env, timeouts, output limits, and cancellation. `GhSourceControlConnector` and `AcliWorkItemConnector` implement read behaviours and stop at machine-readable JSON boundaries. `Maestro.Discovery` compares persisted external snapshots to emit deduplicated normalized events and upsert review opportunities. Phoenix exposes `/api/v1/capabilities` and `/api/v1/opportunities`; React consumes generated OpenAPI types with exhaustive switches and immutable view models.

**Tech Stack:** Elixir, Phoenix, Ecto SQLite, ExUnit, React, strict TypeScript, Vite, Vitest, Testing Library, OpenAPI code generation, pnpm, `just`.

## Documentation and Artifact Disposition

- **Temporary artifacts:** `docs/superpowers/plans/2026-07-09-cli-connectors-event-discovery.md`, sibling plan files under `docs/superpowers/plans/`, `docs/superpowers/specs/2026-07-09-ai-review-platform-mvp-design.md`
- **Promote if validated:** connector capability matrix and scan-operation notes into `docs/adr/` once the MVP ships; onboarding copy into `apps/web` only after UX review
- **Delete if not durable:** intermediate brainstorm HTML under `.superpowers/brainstorm/` after plans 1–7 are executed

---

## Prerequisites

Plans 1 and 2 MUST be committed before starting this plan:

1. [`2026-07-09-foundation-local-shell.md`](./2026-07-09-foundation-local-shell.md) — polyglot repo, Phoenix/SQLite, React shell, `/api/v1` OpenAPI scaffold, `just` commands, `apps/web/src/api/generated.ts` generation hook
2. [`2026-07-09-repository-policy-configuration.md`](./2026-07-09-repository-policy-configuration.md) — `repositories`, `repository_groups`, `scan_schedules`, configuration APIs

This plan adds connector, event, and discovery domains only. It does NOT implement `SourceControlEffect`, review posting, pipeline runs, or ACP agents.

## File Map

### Elixir — connector runtime

| Action | Path |
|--------|------|
| Create | `apps/core/lib/maestro/connectors/command_spec.ex` |
| Create | `apps/core/lib/maestro/connectors/command_result.ex` |
| Create | `apps/core/lib/maestro/connectors/runner.ex` |
| Create | `apps/core/lib/maestro/connectors/env_sanitizer.ex` |
| Create | `apps/core/lib/maestro/connectors/capability.ex` |
| Create | `apps/core/lib/maestro/connectors/supported_versions.ex` |
| Create | `apps/core/lib/maestro/connectors/behaviours/source_control_reader.ex` |
| Create | `apps/core/lib/maestro/connectors/behaviours/work_item_reader.ex` |
| Create | `apps/core/lib/maestro/connectors/github/types.ex` |
| Create | `apps/core/lib/maestro/connectors/github/gh_source_control_connector.ex` |
| Create | `apps/core/lib/maestro/connectors/jira/types.ex` |
| Create | `apps/core/lib/maestro/connectors/jira/acli_work_item_connector.ex` |
| Create | `apps/core/lib/maestro/capabilities.ex` |
| Create | `apps/core/priv/connector_exec` |

### Elixir — events and discovery

| Action | Path |
|--------|------|
| Create | `apps/core/lib/maestro/events/event_type.ex` |
| Create | `apps/core/lib/maestro/events/normalized_event.ex` |
| Create | `apps/core/lib/maestro/events/idempotency.ex` |
| Create | `apps/core/lib/maestro/events/snapshot_comparator.ex` |
| Create | `apps/core/lib/maestro/events/events.ex` |
| Create | `apps/core/lib/maestro/discovery/jira_key_extractor.ex` |
| Create | `apps/core/lib/maestro/discovery/review_opportunity.ex` |
| Create | `apps/core/lib/maestro/discovery/manual_scanner.ex` |
| Create | `apps/core/lib/maestro/discovery/scheduled_coordinator.ex` |
| Create | `apps/core/lib/maestro/discovery/discovery.ex` |
| Create | `apps/core/test/support/discovery_fixtures.ex` |

### Elixir — web API

| Action | Path |
|--------|------|
| Modify | `apps/core/lib/maestro_web/router.ex` |
| Create | `apps/core/lib/maestro_web/controllers/capabilities_controller.ex` |
| Create | `apps/core/lib/maestro_web/controllers/opportunities_controller.ex` |
| Create | `apps/core/lib/maestro_web/controllers/scans_controller.ex` |
| Create | `apps/core/lib/maestro_web/json/capabilities_json.ex` |
| Create | `apps/core/lib/maestro_web/json/opportunities_json.ex` |
| Modify | `apps/core/lib/maestro_web/api_spec.ex` |
| Create | `apps/core/lib/maestro_web/schemas/discovery_api.ex` |

### Elixir — persistence

| Action | Path |
|--------|------|
| Create | `apps/core/lib/maestro/events/schemas/external_subject.ex` |
| Create | `apps/core/lib/maestro/events/schemas/external_snapshot.ex` |
| Create | `apps/core/lib/maestro/events/schemas/normalized_event.ex` |
| Create | `apps/core/lib/maestro/discovery/schemas/review_opportunity.ex` |
| Create | `apps/core/priv/repo/migrations/20260709120000_create_external_subjects_and_snapshots.exs` |
| Create | `apps/core/priv/repo/migrations/20260709130000_create_normalized_events.exs` |
| Create | `apps/core/priv/repo/migrations/20260709140000_create_review_opportunities.exs` |

### Elixir — config and supervision

| Action | Path |
|--------|------|
| Create | `apps/core/config/connectors.exs` |
| Modify | `apps/core/config/config.exs` |
| Modify | `apps/core/lib/maestro/application.ex` |

### Elixir — tests and fakes

| Action | Path |
|--------|------|
| Create | `apps/core/test/support/fakes/gh` |
| Create | `apps/core/test/support/fakes/acli` |
| Create | `apps/core/test/support/connector_case.ex` |
| Create | `apps/core/test/support/fixtures/github/pr_list.json` |
| Create | `apps/core/test/support/fixtures/github/pr_view.json` |
| Create | `apps/core/test/support/fixtures/github/pr_reviews.json` |
| Create | `apps/core/test/support/fixtures/jira/work_item.json` |
| Create | `apps/core/test/maestro/connectors/command_spec_test.exs` |
| Create | `apps/core/test/maestro/connectors/runner_test.exs` |
| Create | `apps/core/test/maestro/connectors/capability_test.exs` |
| Create | `apps/core/test/maestro/connectors/github/gh_source_control_connector_test.exs` |
| Create | `apps/core/test/maestro/connectors/jira/acli_work_item_connector_test.exs` |
| Create | `apps/core/test/maestro/events/idempotency_test.exs` |
| Create | `apps/core/test/maestro/events/snapshot_comparator_test.exs` |
| Create | `apps/core/test/maestro/discovery/jira_key_extractor_test.exs` |
| Create | `apps/core/test/maestro/discovery/manual_scanner_test.exs` |
| Create | `apps/core/test/maestro/discovery/scheduled_coordinator_test.exs` |
| Create | `apps/core/test/maestro_web/controllers/capabilities_controller_test.exs` |
| Create | `apps/core/test/maestro_web/controllers/opportunities_controller_test.exs` |

### React — UI

| Action | Path |
|--------|------|
| Create | `apps/web/src/lib/exhaustive.ts` |
| Create | `apps/web/src/lib/opportunityStatus.ts` |
| Create | `apps/web/src/api/opportunities.ts` |
| Create | `apps/web/src/api/capabilities.ts` |
| Create | `apps/web/src/components/capabilities/CapabilityChecklist.tsx` |
| Create | `apps/web/src/components/opportunities/OpportunityCard.tsx` |
| Create | `apps/web/src/components/opportunities/MissingJiraWarning.tsx` |
| Create | `apps/web/src/pages/OpportunitiesPage.tsx` |
| Create | `apps/web/src/pages/OnboardingPage.tsx` |
| Modify | `apps/web/src/App.tsx` |
| Create | `apps/web/src/pages/OpportunitiesPage.test.tsx` |
| Create | `apps/web/src/components/capabilities/CapabilityChecklist.test.tsx` |

---

## Shared Contracts (do not rename)

### Command and capability error codes

```elixir
# apps/core/lib/maestro/connectors/command_result.ex (error codes used across tasks)
:error_timeout
:error_output_limit
:error_nonzero_exit
:error_signal
:error_spawn
:error_cancelled
:error_unsupported_version
:error_unauthenticated
:error_malformed_output
```

### Normalized event types (snake_case persisted; dotted logical name in payload)

```elixir
# apps/core/lib/maestro/events/event_type.ex
:pull_request_opened
:pull_request_synchronize
:pull_request_closed
:pull_request_merged
:pull_request_comment_changed
:pull_request_ci_changed
:review_requested
```

### Review opportunity statuses

```elixir
# apps/core/lib/maestro/discovery/review_opportunity.ex
:open
:stale
:closed
```

### Supported CLI versions (single source; fake fixtures MUST match)

```elixir
# apps/core/lib/maestro/connectors/supported_versions.ex
@gh_version "2.55.0"
@acli_version "1.2.3"
```

---

### Task 1: Typed `CommandSpec`

**Files:**
- Create: `apps/core/lib/maestro/connectors/command_spec.ex`
- Test: `apps/core/test/maestro/connectors/command_spec_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
# apps/core/test/maestro/connectors/command_spec_test.exs
defmodule Maestro.Connectors.CommandSpecTest do
  use ExUnit.Case, async: true

  alias Maestro.Connectors.CommandSpec

  test "builds an argument-vector spec without shell interpolation" do
    spec =
      CommandSpec.new!(%{
        capability: :gh_list_pull_requests,
        executable: "gh",
        args: ["pr", "list", "--json", "number,title"],
        cwd: "/tmp/maestro-work",
        env: %{"GH_HOST" => "github.com"},
        timeout_ms: 30_000,
        max_stdout_bytes: 1_048_576,
        max_stderr_bytes: 262_144
      })

    assert spec.capability == :gh_list_pull_requests
    assert spec.args == ["pr", "list", "--json", "number,title"]
    assert spec.executable == "gh"
    refute Map.has_key?(spec, :shell)
  end

  test "rejects empty args that embed shell metacharacters in executable path" do
    assert_raise ArgumentError, fn ->
      CommandSpec.new!(%{
        capability: :gh_version,
        executable: "gh;rm",
        args: ["--version"],
        cwd: "/tmp",
        env: %{},
        timeout_ms: 1_000,
        max_stdout_bytes: 1_024,
        max_stderr_bytes: 1_024
      })
    end
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/connectors/command_spec_test.exs`
Expected: FAIL with `module Maestro.Connectors.CommandSpec is not available`

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/connectors/command_spec.ex
defmodule Maestro.Connectors.CommandSpec do
  @moduledoc false

  @enforce_keys [
    :capability,
    :executable,
    :args,
    :cwd,
    :env,
    :timeout_ms,
    :max_stdout_bytes,
    :max_stderr_bytes
  ]
  defstruct @enforce_keys

  @type capability ::
          :gh_version
          | :gh_auth_status
          | :gh_list_pull_requests
          | :gh_view_pull_request
          | :gh_pull_request_reviews
          | :gh_submit_review
          | :acli_version
          | :acli_auth_status
          | :acli_view_work_item

  @type t :: %__MODULE__{
          capability: capability(),
          executable: String.t(),
          args: [String.t()],
          cwd: String.t(),
          env: %{String.t() => String.t()},
          timeout_ms: pos_integer(),
          max_stdout_bytes: pos_integer(),
          max_stderr_bytes: pos_integer()
        }

  @spec new!(map()) :: t()
  def new!(attrs) do
    struct!(__MODULE__, attrs)
    |> validate!()
  end

  defp validate!(%__MODULE__{executable: executable} = spec) do
    if String.match?(executable, ~r/[;&|`$]/) do
      raise ArgumentError, "executable must be a plain path or name"
    end

    spec
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/connectors/command_spec_test.exs`
Expected: `2 tests, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/connectors/command_spec.ex apps/core/test/maestro/connectors/command_spec_test.exs
git commit -m "$(cat <<'EOF'
feat: add typed connector CommandSpec

EOF
)"
```

---

### Task 2: Typed `CommandResult`

**Files:**
- Create: `apps/core/lib/maestro/connectors/command_result.ex`
- Modify: `apps/core/test/maestro/connectors/command_spec_test.exs`
- Test: `apps/core/test/maestro/connectors/command_result_test.exs` (inline via modified file)

- [ ] **Step 1: Write the failing test**

```elixir
# apps/core/test/maestro/connectors/command_result_test.exs
defmodule Maestro.Connectors.CommandResultTest do
  use ExUnit.Case, async: true

  alias Maestro.Connectors.CommandResult

  test "success result stores bounded stdout and recorded version" do
    result =
      CommandResult.ok(%{
        exit_code: 0,
        stdout: ~s({"ok":true}),
        stderr: "",
        duration_ms: 12,
        executable_version: "2.55.0",
        truncated_stdout?: false,
        truncated_stderr?: false
      })

    assert {:ok, payload} = result
    assert payload.exit_code == 0
    assert payload.executable_version == "2.55.0"
  end

  test "error result is tagged and exhaustive" do
    result = CommandResult.err(:error_timeout, %{duration_ms: 30_000})
    assert {:error, :error_timeout, %{duration_ms: 30_000}} = result
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/connectors/command_result_test.exs`
Expected: FAIL with `module Maestro.Connectors.CommandResult is not available`

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/connectors/command_result.ex
defmodule Maestro.Connectors.CommandResult do
  @moduledoc false

  @type error_code ::
          :error_timeout
          | :error_output_limit
          | :error_nonzero_exit
          | :error_signal
          | :error_spawn
          | :error_cancelled
          | :error_unsupported_version
          | :error_unauthenticated
          | :error_malformed_output

  @type success :: %{
          exit_code: 0,
          stdout: String.t(),
          stderr: String.t(),
          duration_ms: non_neg_integer(),
          executable_version: String.t() | nil,
          truncated_stdout?: boolean(),
          truncated_stderr?: boolean()
        }

  @type error_meta :: map()
  @type t :: {:ok, success()} | {:error, error_code(), error_meta()}

  @spec ok(map()) :: t()
  def ok(attrs) do
    payload =
      Map.merge(
        %{
          exit_code: 0,
          stdout: "",
          stderr: "",
          duration_ms: 0,
          executable_version: nil,
          truncated_stdout?: false,
          truncated_stderr?: false
        },
        attrs
      )

    {:ok, payload}
  end

  @spec err(error_code(), error_meta()) :: t()
  def err(code, meta \\ %{}) when is_atom(code) and is_map(meta) do
    {:error, code, meta}
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/connectors/command_result_test.exs`
Expected: `2 tests, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/connectors/command_result.ex apps/core/test/maestro/connectors/command_result_test.exs
git commit -m "$(cat <<'EOF'
feat: add typed connector CommandResult

EOF
)"
```

---

### Task 3: Port-based `Runner` with sanitized env, timeout, limits, cancellation

**Files:**
- Create: `apps/core/lib/maestro/connectors/env_sanitizer.ex`
- Create: `apps/core/lib/maestro/connectors/runner.ex`
- Create: `apps/core/priv/connector_exec`
- Create: `apps/core/test/support/fakes/gh`
- Create: `apps/core/test/maestro/connectors/runner_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
# apps/core/test/maestro/connectors/runner_test.exs
defmodule Maestro.Connectors.RunnerTest do
  use ExUnit.Case, async: false

  alias Maestro.Connectors.{CommandSpec, Runner}

  @fake_gh Path.expand("../../support/fakes/gh", __DIR__)

  setup do
    on_exit(fn -> Runner.stop_all() end)
    :ok
  end

  test "runs executable with argument vector and no shell" do
    spec =
      CommandSpec.new!(%{
        capability: :gh_version,
        executable: @fake_gh,
        args: ["--version"],
        cwd: System.tmp_dir!(),
        env: %{"PARENT_SECRET" => "must-not-leak"},
        timeout_ms: 5_000,
        max_stdout_bytes: 4_096,
        max_stderr_bytes: 1_024
      })

    assert {:ok, result} = Runner.run(spec, allowlist: ["PATH", "HOME", "USER"])
    assert result.exit_code == 0
    assert result.stdout =~ "gh version 2.55.0"
    refute result.stdout =~ "PARENT_SECRET"
  end

  test "returns timeout error and kills process" do
    spec =
      CommandSpec.new!(%{
        capability: :gh_version,
        executable: @fake_gh,
        args: ["--sleep", "2000"],
        cwd: System.tmp_dir!(),
        env: %{},
        timeout_ms: 100,
        max_stdout_bytes: 1_024,
        max_stderr_bytes: 1_024
      })

    assert {:error, :error_timeout, _} = Runner.run(spec, allowlist: [])
  end

  test "truncates oversized stdout" do
    spec =
      CommandSpec.new!(%{
        capability: :gh_version,
        executable: @fake_gh,
        args: ["--big-output"],
        cwd: System.tmp_dir!(),
        env: %{},
        timeout_ms: 5_000,
        max_stdout_bytes: 32,
        max_stderr_bytes: 1_024
      })

    assert {:error, :error_output_limit, meta} = Runner.run(spec, allowlist: [])
    assert meta.truncated_stdout? == true
  end

  test "cancels in-flight execution" do
    spec =
      CommandSpec.new!(%{
        capability: :gh_version,
        executable: @fake_gh,
        args: ["--sleep", "5000"],
        cwd: System.tmp_dir!(),
        env: %{},
        timeout_ms: 30_000,
        max_stdout_bytes: 1_024,
        max_stderr_bytes: 1_024
      })

    parent = self()

    task =
      Task.async(fn ->
        send(parent, :started)
        Runner.run(spec, allowlist: [])
      end)

    assert_receive :started, 1_000
    assert :ok = Runner.cancel(task.pid)
    assert {:error, :error_cancelled, _} = Task.await(task)
  end
end
```

Create fake executable:

```bash
#!/usr/bin/env bash
# apps/core/test/support/fakes/gh
set -euo pipefail
case "${1:-}" in
  --version)
    echo "gh version 2.55.0 (test-fixture)"
    ;;
  --sleep)
    sleep "${2:-1}"
    ;;
  --big-output)
    python3 - <<'PY'
print("x" * 5000)
PY
    ;;
  *)
    echo "unknown arg" >&2
    exit 2
    ;;
esac
```

- [ ] **Step 2: Run test to verify it fails**

Run: `chmod +x apps/core/test/support/fakes/gh && cd apps/core && mix test test/maestro/connectors/runner_test.exs`
Expected: FAIL with `module Maestro.Connectors.Runner is not available`

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/connectors/env_sanitizer.ex
defmodule Maestro.Connectors.EnvSanitizer do
  @moduledoc false

  @spec sanitize(map(), [String.t()]) :: [{String.t(), String.t()}]
  def sanitize(requested_env, allowlist) when is_map(requested_env) do
    allowlist
    |> Enum.filter(&Map.has_key?(requested_env, &1))
    |> Enum.map(fn key -> {key, Map.fetch!(requested_env, key)} end)
  end
end
```

```elixir
# apps/core/lib/maestro/connectors/runner.ex
defmodule Maestro.Connectors.Runner do
  @moduledoc false

  use GenServer

  alias Maestro.Connectors.{CommandResult, CommandSpec, EnvSanitizer}

  @registry __MODULE__.Registry

  def start_link(_), do: GenServer.start_link(__MODULE__, %{}, name: __MODULE__)

  @spec run(CommandSpec.t(), keyword()) :: CommandResult.t()
  def run(%CommandSpec{} = spec, opts) do
    allowlist = Keyword.fetch!(opts, :allowlist)
    env = EnvSanitizer.sanitize(spec.env, allowlist)
    started_at = System.monotonic_time(:millisecond)
    stderr_path = stderr_path()
    wrapper = Application.app_dir(:maestro, "priv/connector_exec")
    stderr_blocks = max(div(spec.max_stderr_bytes + 511, 512), 1)

    port =
      Port.open(
        {:spawn_executable, String.to_charlist(wrapper)},
        [
          :binary,
          :exit_status,
          {:args,
           [
             stderr_path,
             Integer.to_string(stderr_blocks),
             spec.executable | spec.args
           ]},
          {:cd, spec.cwd},
          {:env, env}
        ]
      )

    GenServer.call(__MODULE__, {:track, port, self()})

    try do
      collect(port, spec, started_at, stderr_path)
    after
      GenServer.call(__MODULE__, {:untrack, port})
      File.rm(stderr_path)
    end
  end

  @spec cancel(pid()) :: :ok
  def cancel(runner_caller_pid) do
    GenServer.call(__MODULE__, {:cancel, runner_caller_pid})
  end

  @spec stop_all() :: :ok
  def stop_all, do: GenServer.call(__MODULE__, :stop_all)

  defp collect(port, spec, started_at, stderr_path) do
    receive_loop(port, spec, started_at, stderr_path, "", false)
  end

  defp receive_loop(port, spec, started_at, stderr_path, out, out_trunc?) do
    receive
      {^port, {:data, data}} ->
        {out, out_trunc?} = append_bounded(out, data, spec.max_stdout_bytes)

        if out_trunc? do
          Port.close(port)

          {:error, :error_output_limit,
           %{
             truncated_stdout?: true,
             truncated_stderr?: false,
             duration_ms: System.monotonic_time(:millisecond) - started_at
           }}
        else
          receive_loop(port, spec, started_at, stderr_path, out, out_trunc?)
        end

      {^port, {:exit_status, status}} ->
        duration_ms = System.monotonic_time(:millisecond) - started_at
        {err, err_trunc?} = read_stderr(stderr_path, spec.max_stderr_bytes)

        cond do
          err_trunc? ->
            CommandResult.err(:error_output_limit, %{
              stderr: err,
              truncated_stdout?: out_trunc?,
              truncated_stderr?: true,
              duration_ms: duration_ms
            })

          status == 0 ->
            CommandResult.ok(%{
              stdout: out,
              stderr: err,
              duration_ms: duration_ms,
              executable_version: parse_version(spec.capability, out),
              truncated_stdout?: out_trunc?,
              truncated_stderr?: false
            })

          true ->
            CommandResult.err(:error_nonzero_exit, %{
              exit_code: status,
              stderr: err,
              duration_ms: duration_ms
            })
        end
    after
      spec.timeout_ms ->
        Port.close(port)

        CommandResult.err(:error_timeout, %{
          duration_ms: System.monotonic_time(:millisecond) - started_at
        })
    end
  end

  defp append_bounded(acc, data, max) do
    combined = acc <> data

    if byte_size(combined) > max do
      {binary_part(combined, 0, max), true}
    else
      {combined, false}
    end
  end

  defp read_stderr(path, max) do
    case File.read(path) do
      {:ok, data} when byte_size(data) > max ->
        {binary_part(data, 0, max), true}

      {:ok, data} ->
        {data, false}

      {:error, :enoent} ->
        {"", false}
    end
  end

  defp stderr_path do
    unique = System.unique_integer([:positive, :monotonic])
    Path.join(System.tmp_dir!(), "maestro-connector-stderr-#{unique}")
  end

  defp parse_version(capability, stdout)
       when capability in [:gh_version, :gh_auth_status, :gh_list_pull_requests] do
    case Regex.run(~r/gh version (\d+\.\d+\.\d+)/, stdout) do
      [_, version] -> version
      _ -> nil
    end
  end

  defp parse_version(capability, stdout)
       when capability in [:acli_version, :acli_auth_status, :acli_view_work_item] do
    case Regex.run(~r/acli version (\d+\.\d+\.\d+)/, stdout) do
      [_, version] -> version
      _ -> nil
    end
  end

  defp parse_version(_capability, _stdout), do: nil

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call({:track, port, caller}, _from, state) do
    Process.monitor(caller)
    {:reply, :ok, Map.put(state, port, caller)}
  end

  def handle_call({:untrack, port}, _from, state), do: {:reply, :ok, Map.delete(state, port)}

  def handle_call({:cancel, caller}, _from, state) do
    ports =
      state
      |> Enum.filter(fn {_port, owner} -> owner == caller end)
      |> Enum.map(fn {port, _} -> port end)

    Enum.each(ports, &Port.close/1)
    {:reply, :ok, state}
  end

  def handle_call(:stop_all, _from, state) do
    Enum.each(Map.keys(state), &Port.close/1)
    {:reply, :ok, %{}}
  end

  @impl true
  def handle_info({:DOWN, _, :process, pid, _}, state) do
    ports =
      state
      |> Enum.filter(fn {_port, owner} -> owner == pid end)
      |> Enum.map(fn {port, _} -> port end)

    Enum.each(ports, &Port.close/1)
    new_state = Enum.reduce(ports, state, &Map.delete(&2, &1))
    {:noreply, new_state}
  end
end
```

Create `apps/core/priv/connector_exec` as a fixed wrapper. It never evaluates
connector arguments as shell source; `"$@"` preserves the original argument
vector. The file-size limit prevents an unbounded stderr file:

```bash
#!/usr/bin/env bash
set -euo pipefail

stderr_path="$1"
stderr_blocks="$2"
shift 2

ulimit -f "$stderr_blocks"
exec "$@" 2>"$stderr_path"
```

Add `Runner` to `apps/core/lib/maestro/application.ex` children list.

- [ ] **Step 4: Run test to verify it passes**

Run: `chmod +x apps/core/priv/connector_exec && cd apps/core && mix test test/maestro/connectors/runner_test.exs`
Expected: `4 tests, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/connectors/env_sanitizer.ex apps/core/lib/maestro/connectors/runner.ex apps/core/priv/connector_exec apps/core/test/support/fakes/gh apps/core/test/maestro/connectors/runner_test.exs apps/core/lib/maestro/application.ex
git commit -m "$(cat <<'EOF'
feat: add port-based connector runner with limits and cancellation

EOF
)"
```

---

### Task 4: Capability checks for `gh` and `acli`

**Files:**
- Create: `apps/core/lib/maestro/connectors/supported_versions.ex`
- Create: `apps/core/config/connectors.exs`
- Create: `apps/core/lib/maestro/connectors/capability.ex`
- Create: `apps/core/test/support/fakes/acli`
- Create: `apps/core/test/maestro/connectors/capability_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
# apps/core/test/maestro/connectors/capability_test.exs
defmodule Maestro.Connectors.CapabilityTest do
  use ExUnit.Case, async: false

  alias Maestro.Connectors.Capability

  @fake_gh Path.expand("../../support/fakes/gh", __DIR__)
  @fake_acli Path.expand("../../support/fakes/acli", __DIR__)

  setup do
    Application.put_env(:maestro, :connector_executables, %{
      gh: @fake_gh,
      acli: @fake_acli
    })

    on_exit(fn -> Application.delete_env(:maestro, :connector_executables) end)
    :ok
  end

  test "gh capability passes with supported version and auth" do
    assert {:ok, report} = Capability.check(:github)
    assert report.status == :healthy
    assert report.version == "2.55.0"
    assert report.authenticated? == true
  end

  test "acli capability fails when version unsupported" do
    Application.put_env(:maestro, :connector_executables, %{
      gh: @fake_gh,
      acli: @fake_acli
    })

    assert {:error, :error_unsupported_version, report} =
             Capability.check(:jira, override_versions: %{acli: "0.0.1"})

    assert report.tool == :acli
  end
end
```

Fake `acli`:

```bash
#!/usr/bin/env bash
# apps/core/test/support/fakes/acli
set -euo pipefail
case "${1:-}" in
  --version)
    echo "acli version 1.2.3 (test-fixture)"
    ;;
  auth)
    echo '{"authenticated":true}'
    ;;
  jira)
    cat "$(dirname "$0")/../fixtures/jira/work_item.json"
    ;;
  *)
    echo "unknown" >&2
    exit 2
    ;;
esac
```

- [ ] **Step 2: Run test to verify it fails**

Run: `chmod +x apps/core/test/support/fakes/acli && cd apps/core && mix test test/maestro/connectors/capability_test.exs`
Expected: FAIL with `module Maestro.Connectors.Capability is not available`

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/connectors/supported_versions.ex
defmodule Maestro.Connectors.SupportedVersions do
  @moduledoc false

  @gh_version "2.55.0"
  @acli_version "1.2.3"

  def gh_version, do: @gh_version
  def acli_version, do: @acli_version
end
```

```elixir
# apps/core/lib/maestro/connectors/capability.ex
defmodule Maestro.Connectors.Capability do
  @moduledoc false

  alias Maestro.Connectors.{CommandResult, CommandSpec, Runner, SupportedVersions}

  @type tool :: :gh | :acli
  @type report :: %{
          tool: tool(),
          status: :healthy | :unhealthy,
          version: String.t() | nil,
          authenticated?: boolean(),
          message: String.t()
        }

  @spec check(:github | :jira, keyword()) :: {:ok, report()} | {:error, atom(), report()}
  def check(system, opts \\ [])

  def check(:github, opts) do
    with {:ok, version} <- run_version(:gh, opts),
         :ok <- assert_supported(:gh, version, opts),
         {:ok, auth?} <- run_auth(:gh) do
      {:ok,
       %{
         tool: :gh,
         status: :healthy,
         version: version,
         authenticated?: auth?,
         message: "GitHub CLI ready"
       }}
    else
      {:error, code, meta} ->
        {:error, code,
         %{
           tool: :gh,
           status: :unhealthy,
           version: Map.get(meta, :version),
           authenticated?: Map.get(meta, :authenticated?, false),
           message: Map.get(meta, :message, Atom.to_string(code))
         }}
    end
  end

  def check(:jira, opts) do
    with {:ok, version} <- run_version(:acli, opts),
         :ok <- assert_supported(:acli, version, opts),
         {:ok, auth?} <- run_auth(:acli) do
      {:ok,
       %{
         tool: :acli,
         status: :healthy,
         version: version,
         authenticated?: auth?,
         message: "Jira CLI ready"
       }}
    else
      {:error, code, meta} ->
        {:error, code,
         %{
           tool: :acli,
           status: :unhealthy,
           version: Map.get(meta, :version),
           authenticated?: Map.get(meta, :authenticated?, false),
           message: Map.get(meta, :message, Atom.to_string(code))
         }}
    end
  end

  defp run_version(tool, opts) do
    spec =
      CommandSpec.new!(%{
        capability: version_capability(tool),
        executable: executable(tool),
        args: ["--version"],
        cwd: System.tmp_dir!(),
        env: %{},
        timeout_ms: 5_000,
        max_stdout_bytes: 4_096,
        max_stderr_bytes: 1_024
      })

    case Runner.run(spec, allowlist: allowlist(tool)) do
      {:ok, %{executable_version: version}} when is_binary(version) ->
        override = Keyword.get(opts, :override_versions, %{}) |> Map.get(tool)

        {:ok, override || version}

      {:ok, _} ->
        {:error, :error_malformed_output, %{message: "missing version"}}

      {:error, code, meta} ->
        {:error, code, meta}
    end
  end

  defp run_auth(:gh) do
    spec =
      CommandSpec.new!(%{
        capability: :gh_auth_status,
        executable: executable(:gh),
        args: ["auth", "status"],
        cwd: System.tmp_dir!(),
        env: %{},
        timeout_ms: 5_000,
        max_stdout_bytes: 4_096,
        max_stderr_bytes: 4_096
      })

    case Runner.run(spec, allowlist: allowlist(:gh)) do
      {:ok, %{exit_code: 0}} -> {:ok, true}
      {:error, :error_nonzero_exit, _} -> {:error, :error_unauthenticated, %{authenticated?: false}}
      {:error, code, meta} -> {:error, code, meta}
    end
  end

  defp run_auth(:acli) do
    spec =
      CommandSpec.new!(%{
        capability: :acli_auth_status,
        executable: executable(:acli),
        args: ["auth"],
        cwd: System.tmp_dir!(),
        env: %{},
        timeout_ms: 5_000,
        max_stdout_bytes: 4_096,
        max_stderr_bytes: 4_096
      })

    case Runner.run(spec, allowlist: allowlist(:acli)) do
      {:ok, %{stdout: stdout}} ->
        case Jason.decode(stdout) do
          {:ok, %{"authenticated" => true}} -> {:ok, true}
          _ -> {:error, :error_unauthenticated, %{authenticated?: false}}
        end

      {:error, code, meta} ->
        {:error, code, meta}
    end
  end

  defp assert_supported(:gh, version, _opts) do
    if Version.compare(version, SupportedVersions.gh_version()) != :lt,
      do: :ok,
      else: {:error, :error_unsupported_version, %{version: version}}
  end

  defp assert_supported(:acli, version, opts) do
    required =
      opts
      |> Keyword.get(:override_versions, %{})
      |> Map.get(:acli, SupportedVersions.acli_version())

    if Version.compare(version, required) != :lt,
      do: :ok,
      else: {:error, :error_unsupported_version, %{version: version}}
  end

  defp executable(tool) do
    Application.fetch_env!(:maestro, :connector_executables) |> Map.fetch!(tool)
  end

  defp version_capability(:gh), do: :gh_version
  defp version_capability(:acli), do: :acli_version
  defp allowlist(_), do: []
end
```

Import `config/connectors.exs` from `apps/core/config/config.exs`.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/connectors/capability_test.exs`
Expected: `2 tests, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/connectors/supported_versions.ex apps/core/lib/maestro/connectors/capability.ex apps/core/config/connectors.exs apps/core/config/config.exs apps/core/test/support/fakes/acli apps/core/test/maestro/connectors/capability_test.exs
git commit -m "$(cat <<'EOF'
feat: add gh and acli capability checks

EOF
)"
```

---

### Task 5: Read-only connector behaviours and GitHub adapter

**Files:**
- Create: `apps/core/lib/maestro/connectors/behaviours/source_control_reader.ex`
- Create: `apps/core/lib/maestro/connectors/github/types.ex`
- Create: `apps/core/lib/maestro/connectors/github/gh_source_control_connector.ex`
- Create: `apps/core/test/support/fixtures/github/pr_list.json`
- Create: `apps/core/test/support/fixtures/github/pr_view.json`
- Create: `apps/core/test/maestro/connectors/github/gh_source_control_connector_test.exs`
- Modify: `apps/core/test/support/fakes/gh`

- [ ] **Step 1: Write the failing test**

```elixir
# apps/core/test/maestro/connectors/github/gh_source_control_connector_test.exs
defmodule Maestro.Connectors.GitHub.GhSourceControlConnectorTest do
  use ExUnit.Case, async: false

  alias Maestro.Connectors.GitHub.GhSourceControlConnector

  @fake_gh Path.expand("../../../support/fakes/gh", __DIR__)

  setup do
    Application.put_env(:maestro, :connector_executables, %{gh: @fake_gh, acli: "acli"})
    :ok
  end

  test "lists open pull requests as domain structs without raw gh payload" do
    assert {:ok, prs} =
             GhSourceControlConnector.list_open_pull_requests("acme", "checkout")

    assert [%{number: 42, head_sha: sha, title: title}] = prs
    assert sha == "abc123"
    assert title == "PROJ-123 Add retries"
    refute Map.has_key?(hd(prs), :node_id)
  end

  test "fetches changed files, conversation state, and current head" do
    assert {:ok, [%{path: "lib/retry.ex", patch: patch}]} =
             GhSourceControlConnector.fetch_changed_files("acme", "checkout", 42)

    assert patch =~ "+def retry"

    assert {:ok, conversation} =
             GhSourceControlConnector.fetch_conversation("acme", "checkout", 42)

    assert is_list(conversation.reviews)
    assert is_list(conversation.comments)
    assert is_list(conversation.checks)
    assert {:ok, "abc123"} =
             GhSourceControlConnector.resolve_head("acme", "checkout", 42)
  end
end
```

Extend fake `gh` with deterministic branches for:

```text
pr list                         -> fixtures/github/pr_list.json
pr view                         -> fixtures/github/pr_view.json
api .../pulls/42/files          -> fixtures/github/pr_files.json
api .../pulls/42/reviews        -> fixtures/github/pr_reviews.json
api .../pulls/42/comments       -> fixtures/github/pr_comments.json
api .../pulls/42                -> fixtures/github/pr_view_api.json
pr checks                       -> fixtures/github/pr_checks.json
```

Each branch writes exactly one JSON document to stdout and exits `0`; unknown
arguments write a diagnostic to stderr and exit `64`.

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/connectors/github/gh_source_control_connector_test.exs`
Expected: FAIL with `module GhSourceControlConnector is not available`

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/connectors/behaviours/source_control_reader.ex
defmodule Maestro.Connectors.Behaviours.SourceControlReader do
  @moduledoc false

  @type pull_request_summary :: %{
          number: pos_integer(),
          title: String.t(),
          head_sha: String.t(),
          base_ref: String.t(),
          head_ref: String.t(),
          url: String.t(),
          author_login: String.t() | nil,
          body: String.t() | nil,
          updated_at: DateTime.t()
        }

  @callback list_open_pull_requests(owner :: String.t(), repo :: String.t()) ::
              {:ok, [pull_request_summary()]} | {:error, term()}

  @callback fetch_pull_request(
              owner :: String.t(),
              repo :: String.t(),
              number :: pos_integer()
            ) ::
              {:ok, pull_request_summary()} | {:error, term()}

  @callback fetch_changed_files(
              owner :: String.t(),
              repo :: String.t(),
              number :: pos_integer()
            ) :: {:ok, [map()]} | {:error, term()}

  @callback fetch_conversation(
              owner :: String.t(),
              repo :: String.t(),
              number :: pos_integer()
            ) :: {:ok, map()} | {:error, term()}

  @callback resolve_head(
              owner :: String.t(),
              repo :: String.t(),
              number :: pos_integer()
            ) :: {:ok, String.t()} | {:error, term()}
end
```

```elixir
# apps/core/lib/maestro/connectors/github/gh_source_control_connector.ex
defmodule Maestro.Connectors.GitHub.GhSourceControlConnector do
  @moduledoc false
  @behaviour Maestro.Connectors.Behaviours.SourceControlReader

  alias Maestro.Connectors.{CommandResult, CommandSpec, Runner}

  @impl true
  def list_open_pull_requests(owner, repo) do
    with {:ok, %{stdout: stdout}} <-
           run(:gh_list_pull_requests, [
             "pr",
             "list",
             "--repo",
             owner <> "/" <> repo,
             "--state",
             "open",
             "--json",
             fields()
           ]),
         {:ok, rows} <- Jason.decode(stdout),
         {:ok, mapped} <- map_list(rows, owner, repo) do
      {:ok, mapped}
    end
  end

  @impl true
  def fetch_pull_request(owner, repo, number) do
    with {:ok, %{stdout: stdout}} <-
           run(:gh_view_pull_request, [
             "pr",
             "view",
             Integer.to_string(number),
             "--repo",
             owner <> "/" <> repo,
             "--json",
             fields()
           ]),
         {:ok, row} <- Jason.decode(stdout),
         {:ok, mapped} <- map_one(row) do
      {:ok, mapped}
    else
      {:error, _} = err -> err
      _ -> CommandResult.err(:error_malformed_output, %{})
    end
  end

  @impl true
  def fetch_changed_files(owner, repo, number) do
    path = "repos/#{owner}/#{repo}/pulls/#{number}/files"

    with {:ok, %{stdout: stdout}} <-
           run(:gh_fetch_changed_files, ["api", "--method", "GET", path, "--paginate"]),
         {:ok, rows} when is_list(rows) <- Jason.decode(stdout) do
      {:ok,
       Enum.map(rows, fn row ->
         %{
           path: Map.fetch!(row, "filename"),
           status: Map.fetch!(row, "status"),
           additions: Map.fetch!(row, "additions"),
           deletions: Map.fetch!(row, "deletions"),
           patch: Map.get(row, "patch")
         }
       end)}
    else
      _failure -> {:error, :error_malformed_output}
    end
  end

  @impl true
  def fetch_conversation(owner, repo, number) do
    base = "repos/#{owner}/#{repo}/pulls/#{number}"

    with {:ok, reviews} <- fetch_json_list(:gh_fetch_reviews, ["api", base <> "/reviews"]),
         {:ok, comments} <-
           fetch_json_list(:gh_fetch_review_comments, ["api", base <> "/comments"]),
         {:ok, checks} <-
           fetch_json_list(:gh_fetch_checks, [
             "pr",
             "checks",
             Integer.to_string(number),
             "--repo",
             owner <> "/" <> repo,
             "--json",
             "name,state,link,bucket,event,workflow"
           ]) do
      {:ok, %{reviews: reviews, comments: comments, checks: checks}}
    end
  end

  @impl true
  def resolve_head(owner, repo, number) do
    path = "repos/#{owner}/#{repo}/pulls/#{number}"

    with {:ok, %{stdout: stdout}} <- run(:gh_resolve_head, ["api", path]),
         {:ok, %{"head" => %{"sha" => sha}}} when is_binary(sha) <- Jason.decode(stdout) do
      {:ok, sha}
    else
      _failure -> {:error, :error_malformed_output}
    end
  end

  defp fetch_json_list(capability, args) do
    with {:ok, %{stdout: stdout}} <- run(capability, args),
         {:ok, rows} when is_list(rows) <- Jason.decode(stdout) do
      {:ok, rows}
    else
      _failure -> {:error, :error_malformed_output}
    end
  end

  defp run(capability, args) do
    spec =
      CommandSpec.new!(%{
        capability: capability,
        executable: executable(),
        args: args,
        cwd: System.tmp_dir!(),
        env: %{},
        timeout_ms: 30_000,
        max_stdout_bytes: 2_097_152,
        max_stderr_bytes: 262_144
      })

    case Runner.run(spec, allowlist: []) do
      {:ok, payload} -> {:ok, payload}
      {:error, code, meta} -> {:error, code, meta}
    end
  end

  defp map_list(rows, _owner, _repo) when is_list(rows) do
    Enum.reduce_while(rows, {:ok, []}, fn row, {:ok, acc} ->
      case map_one(row) do
        {:ok, mapped} -> {:cont, {:ok, [mapped | acc]}}
        {:error, _} = err -> {:halt, err}
      end
    end)
    |> case do
      {:ok, list} -> {:ok, Enum.reverse(list)}
      err -> err
    end
  end

  defp map_one(%{"number" => number, "title" => title, "headRefOid" => head_sha} = row) do
    {:ok,
     %{
       number: number,
       title: title,
       head_sha: head_sha,
       base_ref: Map.get(row, "baseRefName", ""),
       head_ref: Map.get(row, "headRefName", ""),
       url: Map.get(row, "url", ""),
       author_login: get_in(row, ["author", "login"]),
       body: Map.get(row, "body"),
       updated_at: parse_time(Map.get(row, "updatedAt"))
     }}
  end

  defp map_one(_), do: {:error, :error_malformed_output}

  defp parse_time(nil), do: DateTime.utc_now()
  defp parse_time(iso), do: DateTime.from_iso8601(iso) |> elem(1)

  defp fields, do: "number,title,headRefOid,baseRefName,headRefName,url,author,body,updatedAt"
  defp executable, do: Application.fetch_env!(:maestro, :connector_executables) |> Map.fetch!(:gh)
end
```

Fixture `apps/core/test/support/fixtures/github/pr_list.json`:

```json
[{"number":42,"title":"PROJ-123 Add retries","headRefOid":"abc123","baseRefName":"main","headRefName":"proj-123-add-retries","url":"https://github.com/acme/checkout/pull/42","author":{"login":"dev"},"body":"Links PROJ-123","updatedAt":"2026-07-09T12:00:00Z"}]
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/connectors/github/gh_source_control_connector_test.exs`
Expected: `1 test, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/connectors/behaviours/source_control_reader.ex apps/core/lib/maestro/connectors/github/types.ex apps/core/lib/maestro/connectors/github/gh_source_control_connector.ex apps/core/test/support/fixtures/github apps/core/test/maestro/connectors/github/gh_source_control_connector_test.exs apps/core/test/support/fakes/gh
git commit -m "$(cat <<'EOF'
feat: add read-only gh source control connector

EOF
)"
```

---

### Task 6: Read-only `acli` work-item adapter

**Files:**
- Create: `apps/core/lib/maestro/connectors/behaviours/work_item_reader.ex`
- Create: `apps/core/lib/maestro/connectors/jira/types.ex`
- Create: `apps/core/lib/maestro/connectors/jira/acli_work_item_connector.ex`
- Create: `apps/core/test/support/fixtures/jira/work_item.json`
- Create: `apps/core/test/maestro/connectors/jira/acli_work_item_connector_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Connectors.Jira.AcliWorkItemConnectorTest do
  use ExUnit.Case, async: false

  alias Maestro.Connectors.Jira.AcliWorkItemConnector

  @fake_acli Path.expand("../../../support/fakes/acli", __DIR__)

  setup do
    Application.put_env(:maestro, :connector_executables, %{gh: "gh", acli: @fake_acli})
    :ok
  end

  test "fetches work item by key" do
    assert {:ok, item} = AcliWorkItemConnector.fetch_work_item("PROJ-123")
    assert item.key == "PROJ-123"
    assert item.summary == "Add retries"
    assert item.status == "In Progress"
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/connectors/jira/acli_work_item_connector_test.exs`
Expected: FAIL with `module AcliWorkItemConnector is not available`

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/connectors/behaviours/work_item_reader.ex
defmodule Maestro.Connectors.Behaviours.WorkItemReader do
  @moduledoc false

  @type work_item :: %{
          key: String.t(),
          summary: String.t(),
          status: String.t(),
          issue_type: String.t(),
          url: String.t() | nil
        }

  @callback fetch_work_item(key :: String.t()) :: {:ok, work_item()} | {:error, term()}
end
```

```elixir
# apps/core/lib/maestro/connectors/jira/acli_work_item_connector.ex
defmodule Maestro.Connectors.Jira.AcliWorkItemConnector do
  @moduledoc false
  @behaviour Maestro.Connectors.Behaviours.WorkItemReader

  alias Maestro.Connectors.{CommandSpec, Runner}

  @impl true
  def fetch_work_item(key) do
    with {:ok, %{stdout: stdout}} <-
           run(["jira", "workitem", "view", "--key", key, "--json"]),
         {:ok, row} <- Jason.decode(stdout),
         {:ok, mapped} <- map_one(row) do
      {:ok, mapped}
    end
  end

  defp run(args) do
    spec =
      CommandSpec.new!(%{
        capability: :acli_view_work_item,
        executable: executable(),
        args: args,
        cwd: System.tmp_dir!(),
        env: %{},
        timeout_ms: 30_000,
        max_stdout_bytes: 1_048_576,
        max_stderr_bytes: 262_144
      })

    case Runner.run(spec, allowlist: []) do
      {:ok, payload} -> {:ok, payload}
      {:error, code, meta} -> {:error, code, meta}
    end
  end

  defp map_one(%{"key" => key, "summary" => summary, "status" => status} = row) do
    {:ok,
     %{
       key: key,
       summary: summary,
       status: status,
       issue_type: Map.get(row, "issueType", "Task"),
       url: Map.get(row, "url")
     }}
  end

  defp map_one(_), do: {:error, :error_malformed_output}
  defp executable, do: Application.fetch_env!(:maestro, :connector_executables) |> Map.fetch!(:acli)
end
```

Fixture `apps/core/test/support/fixtures/jira/work_item.json`:

```json
{"key":"PROJ-123","summary":"Add retries","status":"In Progress","issueType":"Story","url":"https://example.atlassian.net/browse/PROJ-123"}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/connectors/jira/acli_work_item_connector_test.exs`
Expected: `1 test, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/connectors/behaviours/work_item_reader.ex apps/core/lib/maestro/connectors/jira apps/core/test/support/fixtures/jira/work_item.json apps/core/test/maestro/connectors/jira/acli_work_item_connector_test.exs
git commit -m "$(cat <<'EOF'
feat: add read-only acli work item connector

EOF
)"
```

---

### Task 7: External subjects, snapshots, and normalized events schema

**Files:**
- Create: migration and Ecto schemas listed in File Map
- Create: `apps/core/lib/maestro/events/idempotency.ex`
- Create: `apps/core/test/maestro/events/idempotency_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Events.IdempotencyTest do
  use Maestro.DataCase, async: true

  alias Maestro.Events.Idempotency

  test "computes stable key for pull request synchronize" do
    key =
      Idempotency.compute(:pull_request_synchronize, %{
        source_system: "github",
        external_id: "acme/checkout#42",
        head_sha: "abc123"
      })

    assert key == "github:acme/checkout#42:pull_request_synchronize:abc123"
  end

  test "identical inputs produce identical keys" do
    attrs = %{source_system: "github", external_id: "acme/checkout#42", head_sha: "abc123"}
    assert Idempotency.compute(:pull_request_synchronize, attrs) ==
             Idempotency.compute(:pull_request_synchronize, attrs)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/events/idempotency_test.exs`
Expected: FAIL with `module Maestro.Events.Idempotency is not available`

- [ ] **Step 3: Write minimal implementation**

Create migrations:

```elixir
# apps/core/priv/repo/migrations/20260709120000_create_external_subjects_and_snapshots.exs
defmodule Maestro.Repo.Migrations.CreateExternalSubjectsAndSnapshots do
  use Ecto.Migration

  def change do
    create table(:external_subjects, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :repository_id, references(:repositories, type: :binary_id, on_delete: :delete_all), null: false
      add :subject_type, :string, null: false
      add :external_id, :string, null: false
      add :source_system, :string, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:external_subjects, [:repository_id, :subject_type, :external_id])

    create table(:external_snapshots, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :external_subject_id, references(:external_subjects, type: :binary_id, on_delete: :delete_all), null: false
      add :payload_hash, :string, null: false
      add :payload, :map, null: false
      add :observed_at, :utc_datetime_usec, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create index(:external_snapshots, [:external_subject_id, :observed_at])
  end
end
```

```elixir
# apps/core/priv/repo/migrations/20260709130000_create_normalized_events.exs
defmodule Maestro.Repo.Migrations.CreateNormalizedEvents do
  use Ecto.Migration

  def change do
    create table(:normalized_events, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :schema_version, :integer, null: false, default: 1
      add :event_type, :string, null: false
      add :source_system, :string, null: false
      add :organization, :string
      add :workspace, :string
      add :acquisition_mode, :string, null: false
      add :occurred_at, :utc_datetime_usec, null: false
      add :received_at, :utc_datetime_usec, null: false
      add :actor, :string
      add :subject_type, :string, null: false
      add :external_id, :string, null: false
      add :correlation_id, :binary_id
      add :payload, :map, null: false
      add :idempotency_key, :string, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:normalized_events, [:idempotency_key])
  end
end
```

Create `apps/core/lib/maestro/events/event_type.ex`:

```elixir
defmodule Maestro.Events.EventType do
  @moduledoc false

  @types [
    :pull_request_opened,
    :pull_request_synchronize,
    :review_requested,
    :pull_request_comment_changed,
    :pull_request_ci_changed,
    :pull_request_closed,
    :pull_request_merged
  ]

  @type t ::
          :pull_request_opened
          | :pull_request_synchronize
          | :review_requested
          | :pull_request_comment_changed
          | :pull_request_ci_changed
          | :pull_request_closed
          | :pull_request_merged

  @spec values() :: [t()]
  def values, do: @types

  @spec assert!(term()) :: t()
  def assert!(event_type) when event_type in @types, do: event_type

  def assert!(event_type) do
    raise ArgumentError, "unsupported normalized event type: #{inspect(event_type)}"
  end
end
```

Create `apps/core/lib/maestro/events/normalized_event.ex`:

```elixir
defmodule Maestro.Events.NormalizedEvent do
  use Ecto.Schema
  import Ecto.Changeset

  alias Maestro.Events.EventType

  @primary_key {:id, :binary_id, autogenerate: true}
  @event_types Enum.map(EventType.values(), &Atom.to_string/1)

  schema "normalized_events" do
    field :schema_version, :integer, default: 1
    field :event_type, :string
    field :source_system, :string
    field :organization, :string
    field :workspace, :string
    field :acquisition_mode, :string
    field :occurred_at, :utc_datetime_usec
    field :received_at, :utc_datetime_usec
    field :actor, :string
    field :subject_type, :string
    field :external_id, :string
    field :correlation_id, :binary_id
    field :payload, :map
    field :idempotency_key, :string
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(event, attrs) do
    event
    |> cast(attrs, [
      :schema_version,
      :event_type,
      :source_system,
      :organization,
      :workspace,
      :acquisition_mode,
      :occurred_at,
      :received_at,
      :actor,
      :subject_type,
      :external_id,
      :correlation_id,
      :payload,
      :idempotency_key
    ])
    |> validate_required([
      :schema_version,
      :event_type,
      :source_system,
      :acquisition_mode,
      :occurred_at,
      :received_at,
      :subject_type,
      :external_id,
      :payload,
      :idempotency_key
    ])
    |> validate_inclusion(:event_type, @event_types)
    |> unique_constraint(:idempotency_key)
  end
end
```

Create `apps/core/lib/maestro/events/schemas/external_subject.ex`:

```elixir
defmodule Maestro.Events.ExternalSubject do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "external_subjects" do
    field :subject_type, :string
    field :external_id, :string
    field :source_system, :string
    belongs_to :repository, Maestro.Repositories.Repository
    has_many :snapshots, Maestro.Events.ExternalSnapshot
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(subject, attrs) do
    subject
    |> cast(attrs, [:repository_id, :subject_type, :external_id, :source_system])
    |> validate_required([:repository_id, :subject_type, :external_id, :source_system])
    |> unique_constraint([:repository_id, :subject_type, :external_id])
  end
end
```

Create `apps/core/lib/maestro/events/schemas/external_snapshot.ex`:

```elixir
defmodule Maestro.Events.ExternalSnapshot do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "external_snapshots" do
    field :payload_hash, :string
    field :payload, :map
    field :observed_at, :utc_datetime_usec
    belongs_to :external_subject, Maestro.Events.ExternalSubject
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(snapshot, attrs) do
    snapshot
    |> cast(attrs, [:external_subject_id, :payload_hash, :payload, :observed_at])
    |> validate_required([:external_subject_id, :payload_hash, :payload, :observed_at])
  end
end
```

Create `apps/core/lib/maestro/events/events.ex`:

```elixir
defmodule Maestro.Events do
  import Ecto.Query

  alias Maestro.Events.{EventType, ExternalSnapshot, ExternalSubject, Idempotency, NormalizedEvent}
  alias Maestro.Repo

  def append(attrs) do
    event_type = attrs |> Map.fetch!(:event_type) |> EventType.assert!()
    idempotency_key = Idempotency.compute(event_type, attrs)

    event_attrs =
      attrs
      |> Map.put(:event_type, Atom.to_string(event_type))
      |> Map.put(:idempotency_key, idempotency_key)
      |> Map.put_new(:schema_version, 1)
      |> Map.put_new(:received_at, DateTime.utc_now())

    case Repo.get_by(NormalizedEvent, idempotency_key: idempotency_key) do
      nil -> %NormalizedEvent{} |> NormalizedEvent.changeset(event_attrs) |> Repo.insert()
      _event -> {:ok, :duplicate}
    end
  end

  def latest_snapshot(repository_id, external_id) do
    query =
      from snapshot in ExternalSnapshot,
        join: subject in assoc(snapshot, :external_subject),
        where:
          subject.repository_id == ^repository_id and
            subject.subject_type == "pull_request" and
            subject.external_id == ^external_id,
        order_by: [desc: snapshot.observed_at],
        limit: 1,
        select: snapshot.payload

    query
    |> Repo.one()
    |> decode_snapshot()
  end

  def record_snapshot(repository_id, external_id, payload, observed_at) do
    subject = get_or_create_subject(repository_id, external_id)
    encoded_payload = encode_snapshot(payload)
    payload_hash = :crypto.hash(:sha256, Jason.encode!(encoded_payload)) |> Base.encode16(case: :lower)

    %ExternalSnapshot{}
    |> ExternalSnapshot.changeset(%{
      external_subject_id: subject.id,
      payload_hash: payload_hash,
      payload: encoded_payload,
      observed_at: observed_at
    })
    |> Repo.insert()
  end

  defp get_or_create_subject(repository_id, external_id) do
    attrs = %{
      repository_id: repository_id,
      subject_type: "pull_request",
      external_id: external_id,
      source_system: "github"
    }

    case Repo.get_by(ExternalSubject,
           repository_id: repository_id,
           subject_type: "pull_request",
           external_id: external_id
         ) do
      nil ->
        %ExternalSubject{}
        |> ExternalSubject.changeset(attrs)
        |> Repo.insert!()

      subject ->
        subject
    end
  end

  defp encode_snapshot(payload) do
    Map.new(payload, fn {key, value} -> {Atom.to_string(key), value} end)
  end

  defp decode_snapshot(nil), do: nil

  defp decode_snapshot(payload) do
    %{
      number: Map.fetch!(payload, "number"),
      head_sha: Map.fetch!(payload, "head_sha"),
      state: Map.fetch!(payload, "state"),
      comments_count: Map.fetch!(payload, "comments_count"),
      ci_state: Map.fetch!(payload, "ci_state")
    }
  end
end
```

```elixir
# apps/core/lib/maestro/events/idempotency.ex
defmodule Maestro.Events.Idempotency do
  @moduledoc false

  alias Maestro.Events.EventType

  @spec compute(EventType.t(), map()) :: String.t()
  def compute(event_type, attrs) do
    EventType.assert!(event_type)

    [
      Map.fetch!(attrs, :source_system),
      Map.fetch!(attrs, :external_id),
      Atom.to_string(event_type),
      Map.get(attrs, :head_sha, Map.get(attrs, :source_event_id, ""))
    ]
    |> Enum.join(":")
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix ecto.migrate && mix test test/maestro/events/idempotency_test.exs`
Expected: `2 tests, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/priv/repo/migrations/20260709120000_create_external_subjects_and_snapshots.exs apps/core/priv/repo/migrations/20260709130000_create_normalized_events.exs apps/core/lib/maestro/events apps/core/test/maestro/events/idempotency_test.exs
git commit -m "$(cat <<'EOF'
feat: add external snapshots and normalized event idempotency

EOF
)"
```

---

### Task 8: Snapshot comparison and PR change events

**Files:**
- Create: `apps/core/lib/maestro/events/snapshot_comparator.ex`
- Create: `apps/core/test/maestro/events/snapshot_comparator_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Events.SnapshotComparatorTest do
  use ExUnit.Case, async: true

  alias Maestro.Events.SnapshotComparator

  test "first observation emits pull_request_opened" do
    new = %{number: 42, head_sha: "abc", state: "OPEN", comments_count: 0, ci_state: "pending"}

    assert [{:pull_request_opened, payload}] = SnapshotComparator.diff(nil, new)
    assert payload.head_sha == "abc"
  end

  test "head change emits pull_request_synchronize" do
    old = %{number: 42, head_sha: "abc", state: "OPEN", comments_count: 0, ci_state: "pending"}
    new = %{number: 42, head_sha: "def", state: "OPEN", comments_count: 0, ci_state: "pending"}

    assert [{:pull_request_synchronize, payload}] = SnapshotComparator.diff(old, new)
    assert payload.previous_head_sha == "abc"
    assert payload.head_sha == "def"
  end

  test "ci change emits pull_request_ci_changed" do
    old = %{number: 42, head_sha: "abc", state: "OPEN", comments_count: 0, ci_state: "pending"}
    new = %{number: 42, head_sha: "abc", state: "OPEN", comments_count: 0, ci_state: "success"}

    assert [{:pull_request_ci_changed, %{ci_state: "success"}}] = SnapshotComparator.diff(old, new)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/events/snapshot_comparator_test.exs`
Expected: FAIL with `module SnapshotComparator is not available`

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/events/snapshot_comparator.ex
defmodule Maestro.Events.SnapshotComparator do
  @moduledoc false

  @snapshot_keys [:number, :head_sha, :state, :comments_count, :ci_state]

  @spec diff(map() | nil, map()) :: [{atom(), map()}]
  def diff(nil, new) do
    [emit(:pull_request_opened, new, %{})]
  end

  def diff(old, new) do
    []
    |> maybe_add(:pull_request_synchronize, old, new, &(&1.head_sha != &2.head_sha), fn o, n ->
      %{previous_head_sha: o.head_sha, head_sha: n.head_sha}
    end)
    |> maybe_add(:pull_request_comment_changed, old, new, &(&1.comments_count != &2.comments_count), fn _o, n ->
      %{comments_count: n.comments_count}
    end)
    |> maybe_add(:pull_request_ci_changed, old, new, &(&1.ci_state != &2.ci_state), fn _o, n ->
      %{ci_state: n.ci_state}
    end)
    |> maybe_add(:pull_request_closed, old, new, &(&1.state != &2.state and &2.state == "CLOSED"), fn _o, n ->
      %{state: n.state}
    end)
    |> maybe_add(:pull_request_merged, old, new, &(&1.state != &2.state and &2.state == "MERGED"), fn _o, n ->
      %{state: n.state}
    end)
  end

  defp maybe_add(acc, type, old, new, predicate, payload_fun) do
    if predicate.(old, new) do
      acc ++ [emit(type, new, payload_fun.(old, new))]
    else
      acc
    end
  end

  defp emit(type, snapshot, extra) do
    base = Map.take(snapshot, @snapshot_keys)
    {type, Map.merge(base, extra)}
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/events/snapshot_comparator_test.exs`
Expected: `3 tests, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/events/snapshot_comparator.ex apps/core/test/maestro/events/snapshot_comparator_test.exs
git commit -m "$(cat <<'EOF'
feat: compare PR snapshots into normalized event candidates

EOF
)"
```

---

### Task 9: Jira-key extraction and ranking

**Files:**
- Create: `apps/core/lib/maestro/discovery/jira_key_extractor.ex`
- Create: `apps/core/test/maestro/discovery/jira_key_extractor_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Discovery.JiraKeyExtractorTest do
  use ExUnit.Case, async: true

  alias Maestro.Discovery.JiraKeyExtractor

  test "ranks explicit link above title and branch" do
    result =
      JiraKeyExtractor.extract(%{
        links: ["https://jira.example/browse/PROJ-9"],
        title: "OTHER-1 title",
        branch: "feature/OTHER-2-thing",
        description: "mentions OTHER-3",
        commit_messages: ["OTHER-4"]
      })

    assert result.primary_key == "PROJ-9"
    assert result.keys == ["PROJ-9", "OTHER-1", "OTHER-2", "OTHER-3", "OTHER-4"]
  end

  test "deduplicates keys" do
    result =
      JiraKeyExtractor.extract(%{
        links: [],
        title: "PROJ-1 and PROJ-1",
        branch: "proj-1",
        description: "",
        commit_messages: []
      })

    assert result.keys == ["PROJ-1"]
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/discovery/jira_key_extractor_test.exs`
Expected: FAIL with `module JiraKeyExtractor is not available`

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/discovery/jira_key_extractor.ex
defmodule Maestro.Discovery.JiraKeyExtractor do
  @moduledoc false

  @key_regex ~r/[A-Z][A-Z0-9]+-\d+/

  @type result :: %{
          keys: [String.t()],
          primary_key: String.t() | nil,
          missing_jira?: boolean()
        }

  @spec extract(map()) :: result()
  def extract(fields) do
    buckets = [
      extract_from_links(Map.get(fields, :links, [])),
      extract_from_text(Map.get(fields, :title, "")),
      extract_from_text(Map.get(fields, :branch, "")),
      extract_from_text(Map.get(fields, :description, "")),
      extract_from_commits(Map.get(fields, :commit_messages, []))
    ]

    keys =
      buckets
      |> List.flatten()
      |> Enum.uniq()

    %{
      keys: keys,
      primary_key: List.first(keys),
      missing_jira?: keys == []
    }
  end

  defp extract_from_links(links) do
    Enum.flat_map(links, fn link ->
      case Regex.run(~r/browse\/([A-Z][A-Z0-9]+-\d+)/, link) do
        [_, key] -> [key]
        _ -> extract_from_text(link)
      end
    end)
  end

  defp extract_from_commits(messages), do: Enum.flat_map(messages, &extract_from_text/1)

  defp extract_from_text(text) when is_binary(text) do
    Regex.scan(@key_regex, text)
    |> Enum.map(fn [key] -> key end)
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/discovery/jira_key_extractor_test.exs`
Expected: `2 tests, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/discovery/jira_key_extractor.ex apps/core/test/maestro/discovery/jira_key_extractor_test.exs
git commit -m "$(cat <<'EOF'
feat: extract and rank Jira keys from pull request text

EOF
)"
```

---

### Task 10: Manual scanner, deduplicated event persistence, review opportunities

**Files:**
- Create: `apps/core/lib/maestro/discovery/manual_scanner.ex`
- Create: `apps/core/lib/maestro/discovery/discovery.ex`
- Create: `apps/core/priv/repo/migrations/20260709140000_create_review_opportunities.exs`
- Create: `apps/core/test/support/discovery_fixtures.ex`
- Create: `apps/core/test/maestro/discovery/manual_scanner_test.exs`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Discovery.ManualScannerTest do
  use Maestro.DataCase, async: false

  alias Maestro.Discovery.ManualScanner
  alias Maestro.Events.NormalizedEvent
  alias Maestro.Discovery.ReviewOpportunity

  import Maestro.RepositoriesFixtures

  setup do
    repo = repository_fixture(%{owner: "acme", name: "checkout"})
    %{repo: repo}
  end

  test "manual scan creates opportunity and deduplicated event", %{repo: repo} do
    assert {:ok, %{events: [event], opportunities: [opp]}} =
             ManualScanner.scan_repository(repo.id, acquisition_mode: "manual")

    assert event.event_type == "pull_request_opened"
    assert opp.status == :open
    assert opp.head_sha == "abc123"

    assert {:ok, %{events: []}} = ManualScanner.scan_repository(repo.id, acquisition_mode: "manual")
    assert 1 == Repo.aggregate(NormalizedEvent, :count)
    assert 1 == Repo.aggregate(ReviewOpportunity, :count)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/discovery/manual_scanner_test.exs`
Expected: FAIL with `module ManualScanner is not available`

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/priv/repo/migrations/20260709140000_create_review_opportunities.exs
defmodule Maestro.Repo.Migrations.CreateReviewOpportunities do
  use Ecto.Migration

  def change do
    create table(:review_opportunities, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :repository_id, references(:repositories, type: :binary_id, on_delete: :delete_all), null: false
      add :pull_request_number, :integer, null: false
      add :external_id, :string, null: false
      add :head_sha, :string, null: false
      add :status, :string, null: false
      add :primary_jira_key, :string
      add :jira_keys, {:array, :string}, null: false, default: []
      add :missing_jira_context?, :boolean, null: false, default: false
      add :title, :string, null: false
      add :last_event_id, references(:normalized_events, type: :binary_id)
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:review_opportunities, [:repository_id, :pull_request_number, :head_sha])
    create index(:review_opportunities, [:status])
  end
end
```

Create `apps/core/lib/maestro/discovery/review_opportunity.ex`:

```elixir
defmodule Maestro.Discovery.ReviewOpportunity do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "review_opportunities" do
    field :pull_request_number, :integer
    field :external_id, :string
    field :head_sha, :string
    field :status, Ecto.Enum, values: [:open, :stale, :closed]
    field :primary_jira_key, :string
    field :jira_keys, {:array, :string}, default: []
    field :missing_jira_context?, :boolean, default: false
    field :title, :string
    field :last_event_id, :binary_id
    belongs_to :repository, Maestro.Repositories.Repository
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(opportunity, attrs) do
    opportunity
    |> cast(attrs, [
      :repository_id,
      :pull_request_number,
      :external_id,
      :head_sha,
      :status,
      :primary_jira_key,
      :jira_keys,
      :missing_jira_context?,
      :title,
      :last_event_id
    ])
    |> validate_required([
      :repository_id,
      :pull_request_number,
      :external_id,
      :head_sha,
      :status,
      :jira_keys,
      :missing_jira_context?,
      :title,
      :last_event_id
    ])
    |> unique_constraint([:repository_id, :pull_request_number, :head_sha])
  end
end
```

Create `apps/core/lib/maestro/discovery/discovery.ex`:

```elixir
defmodule Maestro.Discovery do
  import Ecto.Query

  alias Maestro.Discovery.ReviewOpportunity
  alias Maestro.Repo

  def list_opportunities do
    Repo.all(from opportunity in ReviewOpportunity, order_by: [desc: opportunity.updated_at])
  end

  def upsert_opportunity(repository, pull_request, event, jira) do
    attrs = %{
      repository_id: repository.id,
      pull_request_number: pull_request.number,
      external_id: Integer.to_string(pull_request.number),
      head_sha: pull_request.head_sha,
      status: :open,
      primary_jira_key: jira.primary_key,
      jira_keys: jira.keys,
      missing_jira_context?: jira.missing_jira?,
      title: pull_request.title,
      last_event_id: event.id
    }

    %ReviewOpportunity{}
    |> ReviewOpportunity.changeset(attrs)
    |> Repo.insert(
      on_conflict:
        {:replace,
         [
           :status,
           :primary_jira_key,
           :jira_keys,
           :missing_jira_context?,
           :title,
           :last_event_id,
           :updated_at
         ]},
      conflict_target: [:repository_id, :pull_request_number, :head_sha],
      returning: true
    )
  end
end
```

Create `apps/core/lib/maestro/discovery/manual_scanner.ex`:

```elixir
defmodule Maestro.Discovery.ManualScanner do
  alias Maestro.Connectors.GitHub.GhSourceControlConnector
  alias Maestro.Discovery.JiraKeyExtractor
  alias Maestro.Events
  alias Maestro.Events.SnapshotComparator
  alias Maestro.Repositories

  def scan_repository(repository_id, options) do
    repository = Repositories.get_repository!(repository_id)
    acquisition_mode = Keyword.fetch!(options, :acquisition_mode)
    connector = Keyword.get(options, :source_control_reader, GhSourceControlConnector)

    with {:ok, pull_requests} <-
           connector.list_open_pull_requests(repository.owner, repository.name) do
      scan_pull_requests(repository, pull_requests, acquisition_mode)
    end
  end

  defp scan_pull_requests(repository, pull_requests, acquisition_mode) do
    result =
      Enum.reduce_while(pull_requests, %{events: [], opportunities: []}, fn pull_request, acc ->
        case observe_pull_request(repository, pull_request, acquisition_mode) do
          {:ok, observed} ->
            next = %{
              events: acc.events ++ observed.events,
              opportunities: acc.opportunities ++ observed.opportunities
            }

            {:cont, next}

          {:error, reason} ->
            {:halt, {:error, reason}}
        end
      end)

    case result do
      {:error, reason} -> {:error, reason}
      observed -> {:ok, observed}
    end
  end

  defp observe_pull_request(repository, pull_request, acquisition_mode) do
    external_id = Integer.to_string(pull_request.number)
    previous = Events.latest_snapshot(repository.id, external_id)
    snapshot = snapshot(pull_request)
    candidates = SnapshotComparator.diff(previous, snapshot)

    with {:ok, _snapshot} <-
           Events.record_snapshot(repository.id, external_id, snapshot, DateTime.utc_now()) do
      persist_candidates(repository, pull_request, candidates, acquisition_mode)
    end
  end

  defp persist_candidates(repository, pull_request, candidates, acquisition_mode) do
    jira =
      JiraKeyExtractor.extract(%{
        links: [],
        title: pull_request.title,
        branch: pull_request.head_ref,
        description: pull_request.body || "",
        commit_messages: []
      })

    result =
      Enum.reduce_while(candidates, %{events: [], opportunities: []}, fn {event_type, payload},
                                                                       acc ->
        attrs = %{
          event_type: event_type,
          source_system: "github",
          organization: repository.owner,
          workspace: repository.name,
          acquisition_mode: acquisition_mode,
          occurred_at: pull_request.updated_at,
          subject_type: "pull_request",
          external_id: Integer.to_string(pull_request.number),
          head_sha: pull_request.head_sha,
          payload: stringify_keys(payload)
        }

        case Events.append(attrs) do
          {:ok, :duplicate} ->
            {:cont, acc}

          {:ok, event} ->
            case maybe_upsert_opportunity(repository, pull_request, event, event_type, jira) do
              {:ok, nil} ->
                {:cont, %{acc | events: acc.events ++ [event]}}

              {:ok, opportunity} ->
                {:cont,
                 %{
                   events: acc.events ++ [event],
                   opportunities: acc.opportunities ++ [opportunity]
                 }}

              {:error, changeset} ->
                {:halt, {:error, changeset}}
            end

          {:error, changeset} ->
            {:halt, {:error, changeset}}
        end
      end)

    case result do
      {:error, reason} -> {:error, reason}
      observed -> {:ok, observed}
    end
  end

  defp maybe_upsert_opportunity(repository, pull_request, event, event_type, jira)
       when event_type in [:pull_request_opened, :pull_request_synchronize] do
    Maestro.Discovery.upsert_opportunity(repository, pull_request, event, jira)
  end

  defp maybe_upsert_opportunity(_repository, _pull_request, _event, _event_type, _jira) do
    {:ok, nil}
  end

  defp snapshot(pull_request) do
    %{
      number: pull_request.number,
      head_sha: pull_request.head_sha,
      state: "OPEN",
      comments_count: 0,
      ci_state: "pending"
    }
  end

  defp stringify_keys(payload) do
    Map.new(payload, fn {key, value} -> {Atom.to_string(key), value} end)
  end
end
```

Create `apps/core/test/support/discovery_fixtures.ex`:

```elixir
defmodule Maestro.DiscoveryFixtures do
  alias Maestro.Discovery.ReviewOpportunity
  alias Maestro.Events
  alias Maestro.Repo

  import Maestro.RepositoriesFixtures

  def opportunity_fixture(attrs \\ %{}) do
    repository = Map.get_lazy(attrs, :repository, &repository_fixture/0)

    {:ok, event} =
      Events.append(%{
        event_type: :pull_request_opened,
        source_system: "github",
        acquisition_mode: "manual",
        occurred_at: DateTime.utc_now(),
        subject_type: "pull_request",
        external_id: Map.get(attrs, :external_id, "42"),
        head_sha: Map.get(attrs, :head_sha, "abc123"),
        payload: %{"head_sha" => Map.get(attrs, :head_sha, "abc123")}
      })

    defaults = %{
      repository_id: repository.id,
      pull_request_number: 42,
      external_id: "42",
      head_sha: "abc123",
      status: :open,
      jira_keys: ["PROJ-123"],
      primary_jira_key: "PROJ-123",
      missing_jira_context?: false,
      title: "PROJ-123 Add retries",
      last_event_id: event.id
    }

    fixture_attrs = attrs |> Map.drop([:repository]) |> then(&Map.merge(defaults, &1))
    %ReviewOpportunity{} |> ReviewOpportunity.changeset(fixture_attrs) |> Repo.insert!()
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix ecto.migrate && mix test test/maestro/discovery/manual_scanner_test.exs`
Expected: `1 test, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/discovery apps/core/priv/repo/migrations/20260709140000_create_review_opportunities.exs apps/core/test/support/discovery_fixtures.ex apps/core/test/maestro/discovery/manual_scanner_test.exs
git commit -m "$(cat <<'EOF'
feat: add manual scan with deduplicated events and opportunities

EOF
)"
```

---

### Task 11: Scheduled scan coordinator

**Files:**
- Create: `apps/core/lib/maestro/discovery/scheduled_coordinator.ex`
- Create: `apps/core/test/maestro/discovery/scheduled_coordinator_test.exs`
- Modify: `apps/core/lib/maestro/application.ex`

- [ ] **Step 1: Write the failing test**

```elixir
defmodule Maestro.Discovery.ScheduledCoordinatorTest do
  use Maestro.DataCase, async: false

  alias Maestro.Discovery.ScheduledCoordinator

  import Maestro.RepositoriesFixtures

  test "runs due schedules with acquisition_mode scheduled" do
    repo = repository_fixture(%{owner: "acme", name: "checkout"})
    schedule_fixture(%{
      repository_id: repo.id,
      interval_seconds: 900,
      next_run_at: DateTime.utc_now()
    })

    assert :ok = ScheduledCoordinator.run_due(DateTime.utc_now())
    assert 1 == Repo.aggregate(Maestro.Events.NormalizedEvent, :count)
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro/discovery/scheduled_coordinator_test.exs`
Expected: FAIL with `module ScheduledCoordinator is not available`

- [ ] **Step 3: Write minimal implementation**

```elixir
# apps/core/lib/maestro/discovery/scheduled_coordinator.ex
defmodule Maestro.Discovery.ScheduledCoordinator do
  @moduledoc false

  use GenServer

  alias Maestro.Discovery.ManualScanner
  alias Maestro.Repositories

  def start_link(opts), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)

  @spec run_due(DateTime.t()) :: :ok
  def run_due(now), do: GenServer.call(__MODULE__, {:run_due, now})

  @impl true
  def init(opts) do
    interval = Keyword.get(opts, :tick_ms, 60_000)
    schedule_tick(interval)
    {:ok, %{}}
  end

  @impl true
  def handle_call({:run_due, now}, _from, state) do
    execute_due(now)
    {:reply, :ok, state}
  end

  @impl true
  def handle_info(:tick, state) do
    execute_due(DateTime.utc_now())
    schedule_tick(60_000)
    {:noreply, state}
  end

  defp execute_due(now) do
    Repositories.list_due_schedules(now)
    |> Enum.each(fn schedule ->
      ManualScanner.scan_repository(schedule.repository_id, acquisition_mode: "scheduled")
      Repositories.mark_schedule_run(schedule, now)
    end)
  end

  defp schedule_tick(ms), do: Process.send_after(self(), :tick, ms)
end
```

Add to application supervision tree.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro/discovery/scheduled_coordinator_test.exs`
Expected: `1 test, 0 failures`

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro/discovery/scheduled_coordinator.ex apps/core/test/maestro/discovery/scheduled_coordinator_test.exs apps/core/lib/maestro/application.ex
git commit -m "$(cat <<'EOF'
feat: add scheduled scan coordinator for due repositories

EOF
)"
```

---

### Task 12: Capabilities and opportunities HTTP API + OpenAPI

**Files:**
- Modify: `apps/core/lib/maestro_web/api_spec.ex`
- Create: `apps/core/lib/maestro/capabilities.ex`
- Create: `apps/core/lib/maestro_web/schemas/discovery_api.ex`
- Create: controllers and JSON views from File Map
- Modify: `apps/core/lib/maestro_web/router.ex`
- Create: controller tests

- [ ] **Step 1: Write the failing test**

```elixir
defmodule MaestroWeb.OpportunitiesControllerTest do
  use MaestroWeb.ConnCase, async: false

  import Maestro.DiscoveryFixtures

  test "lists review opportunities", %{conn: conn} do
    _opp = opportunity_fixture()

    conn = conn |> authenticated_conn() |> get(~p"/api/v1/opportunities")
    assert [%{"status" => "open", "missing_jira_context" => false}] = json_response(conn, 200)["data"]
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/core && mix test test/maestro_web/controllers/opportunities_controller_test.exs`
Expected: FAIL with route not found or undefined function

- [ ] **Step 3: Write minimal implementation**

Create the opportunity schemas in
`apps/core/lib/maestro_web/schemas/discovery_api.ex`:

```elixir
defmodule MaestroWeb.Schemas.OpportunitySummary do
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "OpportunitySummary",
    type: :object,
    required: [
      :id,
      :pull_request_number,
      :title,
      :head_sha,
      :status,
      :primary_jira_key,
      :jira_keys,
      :missing_jira_context
    ],
    properties: %{
      id: %OpenApiSpex.Schema{type: :string, format: :uuid},
      pull_request_number: %OpenApiSpex.Schema{type: :integer, minimum: 1},
      title: %OpenApiSpex.Schema{type: :string},
      head_sha: %OpenApiSpex.Schema{type: :string},
      status: %OpenApiSpex.Schema{type: :string, enum: ["open", "stale", "closed"]},
      primary_jira_key: %OpenApiSpex.Schema{type: :string, nullable: true},
      jira_keys: %OpenApiSpex.Schema{type: :array, items: %OpenApiSpex.Schema{type: :string}},
      missing_jira_context: %OpenApiSpex.Schema{type: :boolean}
    }
  })
end

defmodule MaestroWeb.Schemas.OpportunitiesResponse do
  require OpenApiSpex

  alias MaestroWeb.Schemas.OpportunitySummary

  OpenApiSpex.schema(%{
    title: "OpportunitiesResponse",
    type: :object,
    required: [:data],
    properties: %{
      data: %OpenApiSpex.Schema{type: :array, items: OpportunitySummary}
    }
  })
end

defmodule MaestroWeb.Schemas.CapabilityItem do
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "CapabilityItem",
    type: :object,
    required: [:id, :healthy, :version, :error],
    properties: %{
      id: %OpenApiSpex.Schema{type: :string},
      healthy: %OpenApiSpex.Schema{type: :boolean},
      version: %OpenApiSpex.Schema{type: :string, nullable: true},
      error: %OpenApiSpex.Schema{type: :string, nullable: true}
    }
  })
end

defmodule MaestroWeb.Schemas.CapabilitiesResponse do
  require OpenApiSpex

  alias MaestroWeb.Schemas.CapabilityItem

  OpenApiSpex.schema(%{
    title: "CapabilitiesResponse",
    type: :object,
    required: [:connectors, :agents, :sandboxes, :ready, :blockers],
    properties: %{
      connectors: %OpenApiSpex.Schema{type: :array, items: CapabilityItem},
      agents: %OpenApiSpex.Schema{type: :array, items: CapabilityItem},
      sandboxes: %OpenApiSpex.Schema{type: :array, items: CapabilityItem},
      ready: %OpenApiSpex.Schema{type: :boolean},
      blockers: %OpenApiSpex.Schema{
        type: :array,
        items: %OpenApiSpex.Schema{type: :string}
      }
    }
  })
end

defmodule MaestroWeb.Schemas.ScanAcceptedResponse do
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "ScanAcceptedResponse",
    type: :object,
    required: [:status],
    properties: %{status: %OpenApiSpex.Schema{type: :string, enum: ["accepted"]}}
  })
end
```

Extend the OpenApiSpex path map in `MaestroWeb.ApiSpec`:

```elixir
"/api/v1/capabilities" => %{
  get: %OpenApiSpex.Operation{
    operationId: "listCapabilities",
    responses: %{200 => {"Capability reports", "application/json", CapabilitiesResponse}}
  }
},
"/api/v1/opportunities" => %{
  get: %OpenApiSpex.Operation{
    operationId: "listOpportunities",
    responses: %{200 => {"Review opportunities", "application/json", OpportunitiesResponse}}
  }
},
"/api/v1/repositories/{repository_id}/scans" => %{
  post: %OpenApiSpex.Operation{
    operationId: "triggerRepositoryScan",
    parameters: [
      OpenApiSpex.Operation.parameter(
        :repository_id,
        :path,
        %OpenApiSpex.Schema{type: :string, format: :uuid},
        "Repository ID",
        required: true
      )
    ],
    responses: %{202 => {"Manual scan accepted", "application/json", ScanAcceptedResponse}}
  }
}
```

Router routes:

```elixir
scope "/api/v1", MaestroWeb do
  pipe_through [:api, :api_authenticated]

  get "/capabilities", CapabilitiesController, :index
  get "/opportunities", OpportunitiesController, :index
end

scope "/api/v1", MaestroWeb do
  pipe_through [:api, :api_authenticated_mutating]

  post "/repositories/:repository_id/scans", ScansController, :create
end
```

Create `apps/core/lib/maestro/capabilities.ex`:

```elixir
defmodule Maestro.Capabilities do
  alias Maestro.Connectors.Capability

  def snapshot do
    connectors = [
      connector_status("github", Capability.check(:github)),
      connector_status("jira", Capability.check(:jira))
    ]

    evaluate(%{connectors: connectors, agents: [], sandboxes: []})
  end

  def evaluate(%{connectors: connectors, agents: agents, sandboxes: sandboxes}) do
    connector_blockers =
      connectors
      |> Enum.reject(& &1.healthy)
      |> Enum.map(&connector_blocker/1)

    blockers = connector_blockers

    %{
      connectors: connectors,
      agents: agents,
      sandboxes: sandboxes,
      ready: blockers == [],
      blockers: blockers
    }
  end

  defp connector_status(id, {:ok, capability}) do
    %{id: id, healthy: true, version: capability.version, error: nil}
  end

  defp connector_status(id, {:error, error, report}) do
    %{id: id, healthy: false, version: Map.get(report, :version), error: error}
  end

  defp connector_blocker(%{id: "github"}), do: :github_unhealthy
  defp connector_blocker(%{id: "jira"}), do: :jira_unhealthy
end
```

`CapabilitiesController.index/2` returns `Maestro.Capabilities.snapshot/0`.
The initial response schema always includes `connectors`, `agents`, `sandboxes`,
`ready`, and `blockers`; Plans 5 and 7 populate the initially empty agent and
sandbox arrays without replacing this operation or schema.

`OpportunitiesController.index/2` returns persisted opportunities including `primary_jira_key`, `jira_keys`, `missing_jira_context`, `head_sha`, `title`, `status`.

Regenerate frontend types:

Run: `pnpm --dir apps/web generate:api`
Expected: updates `apps/web/src/api/generated.ts`

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/core && mix test test/maestro_web/controllers/capabilities_controller_test.exs test/maestro_web/controllers/opportunities_controller_test.exs`
Expected: all tests pass

- [ ] **Step 5: Commit**

```bash
git add apps/core/lib/maestro_web/api_spec.ex apps/core/lib/maestro_web/schemas/discovery_api.ex apps/core/lib/maestro_web apps/core/test/maestro_web/controllers apps/web/src/api/generated.ts
git commit -m "$(cat <<'EOF'
feat: expose capabilities and review opportunities APIs

EOF
)"
```

---

### Task 13: React opportunities dashboard and capability onboarding UI

**Files:**
- Create and modify React files from File Map

- [ ] **Step 1: Write the failing test**

```tsx
// apps/web/src/pages/OpportunitiesPage.test.tsx
import { render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";
import { OpportunitiesPage } from "./OpportunitiesPage";

describe("OpportunitiesPage", () => {
  it("shows missing Jira warning without blocking the card", () => {
    vi.spyOn(global, "fetch").mockResolvedValueOnce(
      new Response(
        JSON.stringify({
          data: [
            {
              id: "opp-1",
              title: "Add retries",
              status: "open",
              head_sha: "abc123",
              primary_jira_key: null,
              jira_keys: [],
              missing_jira_context: true,
            },
          ],
        }),
        { status: 200 }
      )
    );

    render(<OpportunitiesPage />);

    expect(screen.getByText(/incomplete jira context/i)).toBeInTheDocument();
    expect(screen.getByText("Add retries")).toBeInTheDocument();
  });
});
```

```ts
// apps/web/src/lib/exhaustive.ts
export function assertNever(value: never): never {
  throw new Error(`Unhandled case: ${String(value)}`);
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd apps/web && pnpm exec vitest run src/pages/OpportunitiesPage.test.tsx`
Expected: FAIL with `Cannot find module './OpportunitiesPage'`

- [ ] **Step 3: Write minimal implementation**

```tsx
// apps/web/src/components/opportunities/MissingJiraWarning.tsx
export function MissingJiraWarning() {
  return (
    <div role="alert" className="warning">
      Incomplete Jira context. Review may proceed, but ticket context is missing.
    </div>
  );
}
```

```tsx
// apps/web/src/components/opportunities/OpportunityCard.tsx
import type { OpportunitySummary } from "../../api/opportunities";
import { MissingJiraWarning } from "./MissingJiraWarning";
import { opportunityStatusLabel } from "../../lib/opportunityStatus";

export function OpportunityCard({ opportunity }: { opportunity: OpportunitySummary }) {
  return (
    <article>
      <h2>{opportunity.title}</h2>
      <p>{opportunityStatusLabel(opportunity.status)}</p>
      <p>Head: {opportunity.head_sha}</p>
      {opportunity.missing_jira_context ? <MissingJiraWarning /> : null}
    </article>
  );
}
```

```ts
// apps/web/src/lib/opportunityStatus.ts
import { assertNever } from "./exhaustive";

export type OpportunityStatus = "open" | "stale" | "closed";

export function opportunityStatusLabel(status: OpportunityStatus): string {
  switch (status) {
    case "open":
      return "Open";
    case "stale":
      return "Stale";
    case "closed":
      return "Closed";
    default:
      return assertNever(status);
  }
}
```

```tsx
// apps/web/src/pages/OpportunitiesPage.tsx
import { useEffect, useState } from "react";
import { fetchOpportunities, type OpportunitySummary } from "../api/opportunities";
import { OpportunityCard } from "../components/opportunities/OpportunityCard";

export function OpportunitiesPage() {
  const [items, setItems] = useState<readonly OpportunitySummary[]>([]);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const load = async () => {
      try {
        setItems(await fetchOpportunities());
      } catch (loadError: unknown) {
        const message =
          loadError instanceof Error ? loadError.message : "Opportunities could not be loaded";
        setError(message);
      }
    };

    void load();
  }, []);

  if (error !== null) {
    return <p role="alert">{error}</p>;
  }

  return (
    <main>
      <h1>Review Opportunities</h1>
      {items.map((item) => (
        <OpportunityCard key={item.id} opportunity={item} />
      ))}
    </main>
  );
}
```

Create `apps/web/src/api/opportunities.ts`:

```typescript
import { apiGet } from "./client";
import type { components } from "./generated";

export type OpportunitySummary = components["schemas"]["OpportunitySummary"];

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null;
}

function isStringArray(value: unknown): value is readonly string[] {
  return Array.isArray(value) && value.every((item) => typeof item === "string");
}

function isNullableString(value: unknown): value is string | null {
  return value === null || typeof value === "string";
}

function isOpportunity(value: unknown): value is OpportunitySummary {
  if (!isRecord(value)) {
    return false;
  }

  const status = value.status;
  const validStatus = status === "open" || status === "stale" || status === "closed";

  return (
    typeof value.id === "string" &&
    typeof value.pull_request_number === "number" &&
    typeof value.title === "string" &&
    typeof value.head_sha === "string" &&
    isNullableString(value.primary_jira_key) &&
    isStringArray(value.jira_keys) &&
    typeof value.missing_jira_context === "boolean" &&
    validStatus
  );
}

export async function fetchOpportunities(): Promise<readonly OpportunitySummary[]> {
  const body: unknown = await apiGet("/api/v1/opportunities");

  if (!isRecord(body) || !Array.isArray(body.data) || !body.data.every(isOpportunity)) {
    throw new Error("Opportunity response did not match the API contract");
  }

  return body.data;
}
```

Create `apps/web/src/pages/OnboardingPage.tsx`:

```tsx
import { CapabilityChecklist } from "../components/capabilities/CapabilityChecklist";

export function OnboardingPage() {
  return (
    <main>
      <h1>Set up Maestro</h1>
      <p>Maestro requires authenticated GitHub, Jira, and ACP tools.</p>
      <CapabilityChecklist />
    </main>
  );
}
```

`CapabilityChecklist` calls the runtime-decoded `fetchCapabilities` helper in
`apps/web/src/api/capabilities.ts` and renders healthy, unauthenticated,
unsupported-version, unavailable, and malformed-output states exhaustively.
Wire `/onboarding` and `/opportunities` in `App.tsx`.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd apps/web && pnpm exec vitest run src/pages/OpportunitiesPage.test.tsx src/components/capabilities/CapabilityChecklist.test.tsx`
Expected: all tests pass

- [ ] **Step 5: Commit**

```bash
git add apps/web/src/lib/exhaustive.ts apps/web/src/lib/opportunityStatus.ts apps/web/src/api/opportunities.ts apps/web/src/api/capabilities.ts apps/web/src/components/opportunities apps/web/src/components/capabilities apps/web/src/pages/OpportunitiesPage.tsx apps/web/src/pages/OpportunitiesPage.test.tsx apps/web/src/pages/OnboardingPage.tsx apps/web/src/App.tsx
git commit -m "$(cat <<'EOF'
feat: add review opportunities dashboard and capability onboarding UI

EOF
)"
```

---

### Task 14: Plan-level verification

**Files:**
- Verify: `apps/core/lib/maestro/connectors/`, `apps/core/lib/maestro/events/`, `apps/core/lib/maestro/discovery/`
- Verify: `apps/web/src/api/`, `apps/web/src/pages/OpportunitiesPage.tsx`, `apps/web/src/pages/OnboardingPage.tsx`
- Modify: only a file named by a failing command; do not make unrelated cleanup changes

- [ ] **Step 1: Run Elixir tests**

Run: `just test`
Expected: all ExUnit tests pass, including connector contract, event idempotency, snapshot diff, Jira extraction, manual and scheduled scans, and API controllers

- [ ] **Step 2: Run strict TypeScript checks**

Run: `just typecheck`
Expected: no `any`, no type assertions, no `@ts-expect-error`, and exhaustive switches compile

- [ ] **Step 3: Run lint and format checks**

Run: `just lint && just format-check`
Expected: exit code 0

- [ ] **Step 4: Smoke manual scan via HTTP**

Run:

```bash
just start &
sleep 2
curl -s -X POST http://127.0.0.1:4000/api/v1/repositories/<repository_uuid>/scans -H "Content-Type: application/json" -b cookies.txt
curl -s http://127.0.0.1:4000/api/v1/opportunities -b cookies.txt
```

Expected: first command returns `202` with `{"status":"accepted"}`; second returns at least one `open` opportunity when fake `gh` is on `PATH`

- [ ] **Step 5: Commit only if fixes were required**

```bash
git status --short
```

Expected: clean working tree; if fixes were needed, one `fix:` commit per defect

---

## Out of Scope Reminder

- `GhReviewEffectConnector` and any `SourceControlEffect` mutation — Plan 6
- Pipeline runs, workspaces, analyzers — Plans 4 and 5
- Webhooks and remote access — deferred by spec
- Writing Jira comments or GitHub mutations from connectors — explicitly forbidden in this plan

## Acceptance Checklist for Plan 3

- [ ] `CommandSpec` and `CommandResult` are the only connector execution types
- [ ] Subprocesses use `Port` argument vectors; no shell strings
- [ ] Runner enforces env allowlist sanitization, timeout, stdout/stderr limits, and cancellation
- [ ] Fake `gh` and `acli` executables drive contract tests without real accounts
- [ ] Capability checks fail closed on unsupported versions and unauthenticated CLIs
- [ ] `GhSourceControlConnector` and `AcliWorkItemConnector` are read-only
- [ ] Normalized events are append-only with unique idempotency keys
- [ ] Snapshot comparison emits opened, synchronize, CI, comment, close, and merge events
- [ ] Manual and scheduled scans deduplicate events
- [ ] Jira keys are extracted, ranked, and missing Jira marks `missing_jira_context` without blocking opportunity creation
- [ ] `/api/v1/capabilities` and `/api/v1/opportunities` match OpenAPI and generated TS types
- [ ] React UI shows opportunities and incomplete Jira warnings with exhaustive status handling
