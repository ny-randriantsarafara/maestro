# Repository and Policy Configuration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add persistent repository groups, scan schedules, versioned YAML/UI policies, deterministic policy resolution, and configuration screens.

**Architecture:** `Maestro.Repositories` owns repository, group, membership, and schedule records. `Maestro.Policies` validates immutable policy versions and resolves them into a typed `EffectivePolicy`; every field has an explicit merge strategy and security-sensitive fields use deny-wins semantics. Phoenix exposes versioned OpenAPI endpoints and React consumes generated types plus runtime-decoded JSON.

**Tech Stack:** Elixir, Phoenix, Ecto SQLite, YamlElixir, StreamData, OpenApiSpex, React, strict TypeScript, Vitest, Testing Library.

## Documentation and Artifact Disposition

- **Temporary artifacts:** none; this plan remains the execution record for repository and policy configuration.
- **Promote if validated:** policy merge semantics and scope precedence into `docs/adr/`.
- **Delete if not durable:** invalid local policy test fixtures only; retain versioned defaults and tests.

---

## Prerequisites

Complete and commit Plan 1. All commands run from the repository root unless a step specifies another directory.

## File Map

### Repository configuration

- Create: `apps/core/priv/repo/migrations/20260709110000_create_repository_configuration.exs`
- Create: `apps/core/lib/maestro/repositories/repository.ex`
- Create: `apps/core/lib/maestro/repositories/group.ex`
- Create: `apps/core/lib/maestro/repositories/membership.ex`
- Create: `apps/core/lib/maestro/repositories/scan_schedule.ex`
- Create: `apps/core/lib/maestro/repositories.ex`
- Create: `apps/core/test/support/repositories_fixtures.ex`
- Test: `apps/core/test/maestro/repositories_test.exs`

### Policy model and resolution

- Create: `apps/core/priv/repo/migrations/20260709110100_create_policy_records.exs`
- Create: `apps/core/lib/maestro/policies/policy_document.ex`
- Create: `apps/core/lib/maestro/policies/policy_version.ex`
- Create: `apps/core/lib/maestro/policies/policy_snapshot.ex`
- Create: `apps/core/lib/maestro/policies/effective_policy.ex`
- Create: `apps/core/lib/maestro/policies/decoder.ex`
- Create: `apps/core/lib/maestro/policies/merge_registry.ex`
- Create: `apps/core/lib/maestro/policies/merger.ex`
- Create: `apps/core/lib/maestro/policies/resolver.ex`
- Create: `apps/core/lib/maestro/policies/yaml_loader.ex`
- Create: `apps/core/lib/maestro/policies.ex`
- Modify: `config/policies/default.yaml`
- Test: `apps/core/test/maestro/policies/decoder_test.exs`
- Test: `apps/core/test/maestro/policies/merger_test.exs`
- Test: `apps/core/test/maestro/policies/resolver_test.exs`
- Test: `apps/core/test/maestro/policies/yaml_loader_test.exs`

### API and React

- Create: `apps/core/lib/maestro_web/schemas/configuration_schemas.ex`
- Create: `apps/core/lib/maestro_web/controllers/repository_controller.ex`
- Create: `apps/core/lib/maestro_web/controllers/group_controller.ex`
- Create: `apps/core/lib/maestro_web/controllers/schedule_controller.ex`
- Create: `apps/core/lib/maestro_web/controllers/policy_controller.ex`
- Modify: `apps/core/lib/maestro_web/api_spec.ex`
- Modify: `apps/core/lib/maestro_web/router.ex`
- Test: `apps/core/test/maestro_web/controllers/configuration_controller_test.exs`
- Create: `apps/web/src/api/configuration.ts`
- Create: `apps/web/src/api/configuration.test.ts`
- Create: `apps/web/src/features/configuration/ConfigurationPage.tsx`
- Create: `apps/web/src/features/configuration/ConfigurationPage.test.tsx`
- Create: `apps/web/src/features/configuration/EffectivePolicyPanel.tsx`
- Create: `apps/web/src/features/configuration/GroupScheduleEditor.tsx`
- Create: `apps/web/src/features/configuration/PolicyEditor.tsx`
- Modify: `apps/web/src/App.tsx`

### Task 1: Install Policy Parsing and Property-Test Dependencies

**Files:**
- Modify: `apps/core/mix.exs`
- Modify: `apps/core/mix.lock`

- [ ] **Step 1: Install the latest compatible YAML decoder**

Run:

```bash
cd apps/core
mix igniter.install yaml_elixir
```

Expected: `yaml_elixir` is added to `mix.exs` and locked successfully.

- [ ] **Step 2: Install StreamData for tests**

Run:

```bash
cd apps/core
mix igniter.install stream_data --only test
```

Expected: `stream_data` is available in the test environment without a manually invented version.

- [ ] **Step 3: Verify dependency compilation**

Run:

```bash
cd apps/core
mix deps.get
mix compile --warnings-as-errors
```

Expected: both commands exit successfully.

- [ ] **Step 4: Commit**

```bash
git add apps/core/mix.exs apps/core/mix.lock
git commit -m "build: add policy parsing dependencies"
```

### Task 2: Persist Repositories, Groups, Memberships, and Schedules

**Files:**
- Create: repository configuration migration and schemas listed in the file map
- Test: `apps/core/test/maestro/repositories_test.exs`

- [ ] **Step 1: Write the failing repository configuration tests**

Create `apps/core/test/maestro/repositories_test.exs`:

```elixir
defmodule Maestro.RepositoriesTest do
  use Maestro.DataCase, async: true

  alias Maestro.Repositories

  test "stores a GitHub repository with a stable canonical identity" do
    assert {:ok, repository} =
             Repositories.create_repository(%{
               provider: :github,
               external_id: "R_kgDOExample",
               owner: "octo",
               name: "maestro"
             })

    assert repository.canonical_name == "octo/maestro"
  end

  test "rejects duplicate group priorities for one repository" do
    {:ok, repository} =
      Repositories.create_repository(%{
        provider: :github,
        external_id: "R_1",
        owner: "octo",
        name: "maestro"
      })

    {:ok, first_group} = Repositories.create_group(%{name: "platform"})
    {:ok, second_group} = Repositories.create_group(%{name: "security"})

    assert {:ok, _membership} =
             Repositories.add_repository_to_group(repository.id, first_group.id, 10)

    assert {:error, changeset} =
             Repositories.add_repository_to_group(repository.id, second_group.id, 10)

    assert "has already been taken" in errors_on(changeset).priority
  end

  test "requires a positive polling interval" do
    {:ok, repository} =
      Repositories.create_repository(%{
        provider: :github,
        external_id: "R_2",
        owner: "octo",
        name: "maestro"
      })

    assert {:error, changeset} =
             Repositories.create_schedule(%{
               repository_id: repository.id,
               interval_seconds: 0,
               enabled: true
             })

    assert "must be greater than 0" in errors_on(changeset).interval_seconds
  end

  test "lists due schedules and advances the next run in seconds" do
    {:ok, repository} =
      Repositories.create_repository(%{
        provider: :github,
        external_id: "R_3",
        owner: "octo",
        name: "scheduled"
      })

    now = ~U[2026-07-09 20:00:00.000000Z]

    {:ok, schedule} =
      Repositories.create_schedule(%{
        repository_id: repository.id,
        interval_seconds: 900,
        enabled: true,
        next_run_at: now
      })

    assert [due] = Repositories.list_due_schedules(now)
    assert due.id == schedule.id
    assert {:ok, advanced} = Repositories.mark_schedule_run(schedule, now)
    assert advanced.next_run_at == DateTime.add(now, 900, :second)
  end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run:

```bash
cd apps/core
mix test test/maestro/repositories_test.exs
```

Expected: FAIL because `Maestro.Repositories` is undefined.

- [ ] **Step 3: Create the migration**

Create `apps/core/priv/repo/migrations/20260709110000_create_repository_configuration.exs`:

```elixir
defmodule Maestro.Repo.Migrations.CreateRepositoryConfiguration do
  use Ecto.Migration

  def change do
    create table(:repositories, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :provider, :string, null: false
      add :external_id, :string, null: false
      add :owner, :string, null: false
      add :name, :string, null: false
      add :canonical_name, :string, null: false
      add :default_branch, :string
      add :enabled, :boolean, null: false, default: true
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:repositories, [:provider, :external_id])
    create unique_index(:repositories, [:provider, :canonical_name])

    create table(:repository_groups, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :description, :text
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:repository_groups, [:name])

    create table(:repository_group_memberships, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :repository_id, references(:repositories, type: :binary_id, on_delete: :delete_all),
        null: false

      add :group_id,
          references(:repository_groups, type: :binary_id, on_delete: :delete_all),
          null: false

      add :priority, :integer, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:repository_group_memberships, [:repository_id, :group_id])
    create unique_index(:repository_group_memberships, [:repository_id, :priority])

    create table(:scan_schedules, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :repository_id, references(:repositories, type: :binary_id, on_delete: :delete_all),
        null: false

      add :interval_seconds, :integer, null: false
      add :enabled, :boolean, null: false, default: true
      add :last_started_at, :utc_datetime_usec
      add :next_run_at, :utc_datetime_usec
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:scan_schedules, [:repository_id])
  end
end
```

- [ ] **Step 4: Implement the schemas**

Create `apps/core/lib/maestro/repositories/repository.ex`:

```elixir
defmodule Maestro.Repositories.Repository do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "repositories" do
    field :provider, Ecto.Enum, values: [:github]
    field :external_id, :string
    field :owner, :string
    field :name, :string
    field :canonical_name, :string
    field :default_branch, :string
    field :enabled, :boolean, default: true
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(repository, attrs) do
    repository
    |> cast(attrs, [:provider, :external_id, :owner, :name, :default_branch, :enabled])
    |> validate_required([:provider, :external_id, :owner, :name])
    |> put_canonical_name()
    |> unique_constraint([:provider, :external_id])
    |> unique_constraint([:provider, :canonical_name])
  end

  defp put_canonical_name(changeset) do
    owner = get_field(changeset, :owner)
    name = get_field(changeset, :name)

    if is_binary(owner) and is_binary(name) do
      put_change(changeset, :canonical_name, owner <> "/" <> name)
    else
      changeset
    end
  end
end
```

Create `apps/core/lib/maestro/repositories/group.ex`:

```elixir
defmodule Maestro.Repositories.Group do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "repository_groups" do
    field :name, :string
    field :description, :string
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(group, attrs) do
    group
    |> cast(attrs, [:name, :description])
    |> validate_required([:name])
    |> validate_length(:name, min: 1, max: 120)
    |> unique_constraint(:name)
  end
end
```

Create `apps/core/lib/maestro/repositories/membership.ex`:

```elixir
defmodule Maestro.Repositories.Membership do
  use Ecto.Schema
  import Ecto.Changeset

  alias Maestro.Repositories.{Group, Repository}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "repository_group_memberships" do
    belongs_to :repository, Repository
    belongs_to :group, Group
    field :priority, :integer
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(membership, attrs) do
    membership
    |> cast(attrs, [:repository_id, :group_id, :priority])
    |> validate_required([:repository_id, :group_id, :priority])
    |> foreign_key_constraint(:repository_id)
    |> foreign_key_constraint(:group_id)
    |> unique_constraint([:repository_id, :group_id])
    |> unique_constraint([:repository_id, :priority])
  end
end
```

Create `apps/core/lib/maestro/repositories/scan_schedule.ex`:

```elixir
defmodule Maestro.Repositories.ScanSchedule do
  use Ecto.Schema
  import Ecto.Changeset

  alias Maestro.Repositories.Repository

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "scan_schedules" do
    belongs_to :repository, Repository
    field :interval_seconds, :integer
    field :enabled, :boolean, default: true
    field :last_started_at, :utc_datetime_usec
    field :next_run_at, :utc_datetime_usec
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(schedule, attrs) do
    schedule
    |> cast(attrs, [
      :repository_id,
      :interval_seconds,
      :enabled,
      :last_started_at,
      :next_run_at
    ])
    |> validate_required([:repository_id, :interval_seconds, :enabled])
    |> validate_number(:interval_seconds, greater_than: 0)
    |> foreign_key_constraint(:repository_id)
    |> unique_constraint(:repository_id)
  end
end
```

- [ ] **Step 5: Implement the repository context**

Create `apps/core/lib/maestro/repositories.ex`:

```elixir
defmodule Maestro.Repositories do
  import Ecto.Query

  alias Maestro.Repo
  alias Maestro.Repositories.{Group, Membership, Repository, ScanSchedule}

  def list_repositories do
    Repository
    |> order_by([repository], asc: repository.canonical_name)
    |> Repo.all()
  end

  def get_repository!(id), do: Repo.get!(Repository, id)

  def create_repository(attrs) do
    %Repository{}
    |> Repository.changeset(attrs)
    |> Repo.insert()
  end

  def create_group(attrs) do
    %Group{}
    |> Group.changeset(attrs)
    |> Repo.insert()
  end

  def add_repository_to_group(repository_id, group_id, priority) do
    %Membership{}
    |> Membership.changeset(%{
      repository_id: repository_id,
      group_id: group_id,
      priority: priority
    })
    |> Repo.insert()
  end

  def ordered_groups(repository_id) do
    from(group in Group,
      join: membership in Membership,
      on: membership.group_id == group.id,
      where: membership.repository_id == ^repository_id,
      order_by: [asc: membership.priority],
      select: {membership.priority, group}
    )
    |> Repo.all()
  end

  def create_schedule(attrs) do
    %ScanSchedule{}
    |> ScanSchedule.changeset(attrs)
    |> Repo.insert()
  end

  def list_due_schedules(%DateTime{} = now) do
    from(schedule in ScanSchedule,
      where:
        schedule.enabled == true and
          (is_nil(schedule.next_run_at) or schedule.next_run_at <= ^now),
      order_by: [asc: schedule.next_run_at, asc: schedule.id]
    )
    |> Repo.all()
  end

  def mark_schedule_run(%ScanSchedule{} = schedule, %DateTime{} = now) do
    next_run_at = DateTime.add(now, schedule.interval_seconds, :second)

    schedule
    |> ScanSchedule.changeset(%{
      last_started_at: now,
      next_run_at: next_run_at
    })
    |> Repo.update()
  end
end
```

- [ ] **Step 6: Create shared repository fixtures**

Create `apps/core/test/support/repositories_fixtures.ex`:

```elixir
defmodule Maestro.RepositoriesFixtures do
  alias Maestro.Repositories

  def repository_fixture(attrs \\ %{}) do
    defaults = %{
      provider: :github,
      external_id: "R_" <> Ecto.UUID.generate(),
      owner: "octo",
      name: "repository-" <> String.slice(Ecto.UUID.generate(), 0, 8)
    }

    {:ok, repository} = Repositories.create_repository(Map.merge(defaults, attrs))
    repository
  end

  def schedule_fixture(attrs) do
    defaults = %{interval_seconds: 900, enabled: true}
    {:ok, schedule} = Repositories.create_schedule(Map.merge(defaults, attrs))
    schedule
  end
end
```

- [ ] **Step 7: Migrate and run the tests**

Run:

```bash
cd apps/core
mix ecto.migrate
mix test test/maestro/repositories_test.exs
```

Expected: PASS with 3 tests and 0 failures.

- [ ] **Step 8: Commit**

```bash
git add apps/core/priv/repo/migrations/20260709110000_create_repository_configuration.exs \
  apps/core/lib/maestro/repositories \
  apps/core/lib/maestro/repositories.ex \
  apps/core/test/support/repositories_fixtures.ex \
  apps/core/test/maestro/repositories_test.exs
git commit -m "feat: add repository group configuration"
```

### Task 3: Define and Strictly Decode Effective Policies

**Files:**
- Create: `apps/core/lib/maestro/policies/effective_policy.ex`
- Create: `apps/core/lib/maestro/policies/decoder.ex`
- Test: `apps/core/test/maestro/policies/decoder_test.exs`

- [ ] **Step 1: Write failing decoder tests**

Create `apps/core/test/maestro/policies/decoder_test.exs`:

```elixir
defmodule Maestro.Policies.DecoderTest do
  use ExUnit.Case, async: true

  alias Maestro.Policies.Decoder

  test "decodes every supported field" do
    input = %{
      "review_enabled" => true,
      "severity_threshold" => "medium",
      "max_comments" => 8,
      "ignored_paths" => ["dist/**"],
      "analyzers" => %{"correctness" => "required", "architecture" => "advisory"},
      "submit_review" => "approval_required",
      "allow_sensitive_context" => false,
      "redaction" => %{
        "private_path_patterns" => ["^internal/"],
        "personal_identifiers" => [],
        "env_file_globs" => [".env", ".env.*"]
      }
    }

    assert {:ok, policy} = Decoder.decode(input)
    assert policy.severity_threshold == :medium
    assert policy.analyzers.correctness == :required
    assert policy.redaction.env_file_globs == [".env", ".env.*"]
  end

  test "rejects unknown fields instead of ignoring them" do
    assert {:error, %{unknown_fields: ["surprise"]}} = Decoder.decode(%{"surprise" => true})
  end

  test "rejects invalid enum values" do
    assert {:error, %{severity_threshold: "is invalid"}} =
             Decoder.decode(%{"severity_threshold" => "urgent"})
  end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run:

```bash
cd apps/core
mix test test/maestro/policies/decoder_test.exs
```

Expected: FAIL because the policy modules are undefined.

- [ ] **Step 3: Define the typed policy**

Create `apps/core/lib/maestro/policies/effective_policy.ex`:

```elixir
defmodule Maestro.Policies.EffectivePolicy do
  alias __MODULE__.{Analyzers, Redaction}

  @severity_values [:nit, :low, :medium, :high, :blocker]
  @analyzer_values [:disabled, :advisory, :required]
  @effect_values [:disabled, :approval_required]

  @enforce_keys [
    :review_enabled,
    :severity_threshold,
    :max_comments,
    :ignored_paths,
    :analyzers,
    :submit_review,
    :allow_sensitive_context,
    :redaction
  ]
  defstruct @enforce_keys

  @type severity :: :nit | :low | :medium | :high | :blocker
  @type analyzer_mode :: :disabled | :advisory | :required
  @type effect_mode :: :disabled | :approval_required
  @type t :: %__MODULE__{
          review_enabled: boolean(),
          severity_threshold: severity(),
          max_comments: pos_integer(),
          ignored_paths: [String.t()],
          analyzers: Analyzers.t(),
          submit_review: effect_mode(),
          allow_sensitive_context: boolean(),
          redaction: Redaction.t()
        }

  defmodule Analyzers do
    @enforce_keys [:correctness, :security, :tests, :maintainability, :architecture]
    defstruct @enforce_keys

    @type t :: %__MODULE__{
            correctness: Maestro.Policies.EffectivePolicy.analyzer_mode(),
            security: Maestro.Policies.EffectivePolicy.analyzer_mode(),
            tests: Maestro.Policies.EffectivePolicy.analyzer_mode(),
            maintainability: Maestro.Policies.EffectivePolicy.analyzer_mode(),
            architecture: Maestro.Policies.EffectivePolicy.analyzer_mode()
          }
  end

  defmodule Redaction do
    @enforce_keys [:private_path_patterns, :personal_identifiers, :env_file_globs]
    defstruct @enforce_keys

    @type t :: %__MODULE__{
            private_path_patterns: [String.t()],
            personal_identifiers: [String.t()],
            env_file_globs: [String.t()]
          }
  end

  def severity_values, do: @severity_values
  def analyzer_values, do: @analyzer_values
  def effect_values, do: @effect_values

  def defaults do
    %__MODULE__{
      review_enabled: true,
      severity_threshold: :medium,
      max_comments: 8,
      ignored_paths: [],
      analyzers: %Analyzers{
        correctness: :required,
        security: :required,
        tests: :required,
        maintainability: :advisory,
        architecture: :advisory
      },
      submit_review: :approval_required,
      allow_sensitive_context: false,
      redaction: %Redaction{
        private_path_patterns: ["^\\.env", "^config/credentials", "^internal/secret/"],
        personal_identifiers: [],
        env_file_globs: [".env", ".env.*"]
      }
    }
  end
end
```

- [ ] **Step 4: Implement strict decoding**

Create `apps/core/lib/maestro/policies/decoder.ex`:

```elixir
defmodule Maestro.Policies.Decoder do
  alias Maestro.Policies.EffectivePolicy
  alias Maestro.Policies.EffectivePolicy.{Analyzers, Redaction}

  @keys MapSet.new([
          "review_enabled",
          "severity_threshold",
          "max_comments",
          "ignored_paths",
          "analyzers",
          "submit_review",
          "allow_sensitive_context",
          "redaction"
        ])
  @analyzer_keys ~w(correctness security tests maintainability architecture)
  @redaction_keys ~w(private_path_patterns personal_identifiers env_file_globs)

  def decode(input) when is_map(input) do
    unknown_fields =
      input
      |> Map.keys()
      |> MapSet.new()
      |> MapSet.difference(@keys)
      |> MapSet.to_list()
      |> Enum.sort()

    if unknown_fields == [] do
      decode_known(input)
    else
      {:error, %{unknown_fields: unknown_fields}}
    end
  end

  def decode(_input), do: {:error, %{policy: "must be an object"}}

  defp decode_known(input) do
    defaults = EffectivePolicy.defaults()

    with {:ok, review_enabled} <-
           boolean(input, "review_enabled", defaults.review_enabled),
         {:ok, severity_threshold} <-
           enum(input, "severity_threshold", defaults.severity_threshold, EffectivePolicy.severity_values()),
         {:ok, max_comments} <- positive_integer(input, "max_comments", defaults.max_comments),
         {:ok, ignored_paths} <- string_list(input, "ignored_paths", defaults.ignored_paths),
         {:ok, analyzers} <- analyzers(Map.get(input, "analyzers"), defaults.analyzers),
         {:ok, submit_review} <-
           enum(input, "submit_review", defaults.submit_review, EffectivePolicy.effect_values()),
         {:ok, allow_sensitive_context} <-
           boolean(input, "allow_sensitive_context", defaults.allow_sensitive_context),
         {:ok, redaction} <- redaction(Map.get(input, "redaction"), defaults.redaction) do
      {:ok,
       %EffectivePolicy{
         review_enabled: review_enabled,
         severity_threshold: severity_threshold,
         max_comments: max_comments,
         ignored_paths: ignored_paths,
         analyzers: analyzers,
         submit_review: submit_review,
         allow_sensitive_context: allow_sensitive_context,
         redaction: redaction
       }}
    end
  end

  defp boolean(input, key, default) do
    case Map.fetch(input, key) do
      :error -> {:ok, default}
      {:ok, value} when is_boolean(value) -> {:ok, value}
      {:ok, _value} -> {:error, %{String.to_atom(key) => "must be a boolean"}}
    end
  end

  defp positive_integer(input, key, default) do
    case Map.fetch(input, key) do
      :error -> {:ok, default}
      {:ok, value} when is_integer(value) and value > 0 -> {:ok, value}
      {:ok, _value} -> {:error, %{String.to_atom(key) => "must be a positive integer"}}
    end
  end

  defp string_list(input, key, default) do
    case Map.fetch(input, key) do
      :error -> {:ok, default}
      {:ok, value} when is_list(value) ->
        if Enum.all?(value, &is_binary/1) do
          {:ok, Enum.uniq(value)}
        else
          {:error, %{String.to_atom(key) => "must contain only strings"}}
        end

      {:ok, _value} ->
        {:error, %{String.to_atom(key) => "must be a list"}}
    end
  end

  defp enum(input, key, default, allowed) do
    case Map.fetch(input, key) do
      :error ->
        {:ok, default}

      {:ok, value} when is_binary(value) ->
        atom = Enum.find(allowed, &(Atom.to_string(&1) == value))

        if is_nil(atom) do
          {:error, %{String.to_atom(key) => "is invalid"}}
        else
          {:ok, atom}
        end

      {:ok, _value} ->
        {:error, %{String.to_atom(key) => "is invalid"}}
    end
  end

  defp analyzers(nil, defaults), do: {:ok, defaults}

  defp analyzers(input, defaults) when is_map(input) do
    unknown = Map.keys(input) -- @analyzer_keys

    if unknown == [] do
      with {:ok, correctness} <- analyzer(input, "correctness", defaults.correctness),
           {:ok, security} <- analyzer(input, "security", defaults.security),
           {:ok, tests} <- analyzer(input, "tests", defaults.tests),
           {:ok, maintainability} <- analyzer(input, "maintainability", defaults.maintainability),
           {:ok, architecture} <- analyzer(input, "architecture", defaults.architecture) do
        {:ok,
         %Analyzers{
           correctness: correctness,
           security: security,
           tests: tests,
           maintainability: maintainability,
           architecture: architecture
         }}
      end
    else
      {:error, %{analyzers: "contains unknown fields: " <> Enum.join(Enum.sort(unknown), ", ")}}
    end
  end

  defp analyzers(_input, _defaults), do: {:error, %{analyzers: "must be an object"}}

  defp redaction(nil, defaults), do: {:ok, defaults}

  defp redaction(input, defaults) when is_map(input) do
    unknown = Map.keys(input) -- @redaction_keys

    if unknown == [] do
      with {:ok, private_path_patterns} <-
             string_list(input, "private_path_patterns", defaults.private_path_patterns),
           {:ok, personal_identifiers} <-
             string_list(input, "personal_identifiers", defaults.personal_identifiers),
           {:ok, env_file_globs} <-
             string_list(input, "env_file_globs", defaults.env_file_globs) do
        {:ok,
         %Redaction{
           private_path_patterns: private_path_patterns,
           personal_identifiers: personal_identifiers,
           env_file_globs: env_file_globs
         }}
      end
    else
      {:error, %{redaction: "contains unknown fields: " <> Enum.join(Enum.sort(unknown), ", ")}}
    end
  end

  defp redaction(_input, _defaults), do: {:error, %{redaction: "must be an object"}}

  defp analyzer(input, key, default) do
    enum(input, key, default, EffectivePolicy.analyzer_values())
  end
end
```

- [ ] **Step 5: Run the decoder tests**

Run:

```bash
cd apps/core
mix test test/maestro/policies/decoder_test.exs
```

Expected: PASS with 3 tests and 0 failures.

- [ ] **Step 6: Commit**

```bash
git add apps/core/lib/maestro/policies/effective_policy.ex \
  apps/core/lib/maestro/policies/decoder.ex \
  apps/core/test/maestro/policies/decoder_test.exs
git commit -m "feat: define strict review policies"
```

### Task 4: Persist Immutable Policy Versions and Snapshots

**Files:**
- Create: policy migration and Ecto schemas listed in the file map
- Create: `apps/core/lib/maestro/policies.ex`
- Test: `apps/core/test/maestro/policies/persistence_test.exs`

- [ ] **Step 1: Write failing version-activation tests**

Create `apps/core/test/maestro/policies/persistence_test.exs`:

```elixir
defmodule Maestro.Policies.PersistenceTest do
  use Maestro.DataCase, async: true

  alias Maestro.Policies

  test "activating a valid version supersedes the previous active version" do
    {:ok, document} =
      Policies.create_document(%{
        name: "global",
        scope_kind: :global,
        source: :yaml
      })

    {:ok, first} = Policies.add_version(document, %{"max_comments" => 8})
    {:ok, second} = Policies.add_version(document, %{"max_comments" => 4})

    assert {:ok, active} = Policies.activate_version(second.id)
    assert active.status == :active
    assert Policies.get_version!(first.id).status == :superseded
  end

  test "invalid policy content is stored but never activated" do
    {:ok, document} =
      Policies.create_document(%{
        name: "global",
        scope_kind: :global,
        source: :yaml
      })

    assert {:error, invalid} = Policies.add_version(document, %{"unknown" => true})
    assert invalid.status == :invalid
    assert is_map(invalid.validation_errors)
  end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run:

```bash
cd apps/core
mix test test/maestro/policies/persistence_test.exs
```

Expected: FAIL because policy persistence is missing.

- [ ] **Step 3: Create the policy migration**

Create `apps/core/priv/repo/migrations/20260709110100_create_policy_records.exs`:

```elixir
defmodule Maestro.Repo.Migrations.CreatePolicyRecords do
  use Ecto.Migration

  def change do
    create table(:policy_documents, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :scope_kind, :string, null: false
      add :scope_ref, :string
      add :source, :string, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:policy_documents, [:name, :scope_kind, :scope_ref, :source])

    create table(:policy_versions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :document_id, references(:policy_documents, type: :binary_id, on_delete: :delete_all),
        null: false

      add :version, :integer, null: false
      add :content, :map, null: false
      add :content_hash, :string, null: false
      add :status, :string, null: false
      add :validation_errors, :map
      add :activated_at, :utc_datetime_usec
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:policy_versions, [:document_id, :version])
    create index(:policy_versions, [:document_id, :status])

    create table(:policy_snapshots, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :content, :map, null: false
      add :content_hash, :string, null: false
      add :source_version_ids, {:array, :binary_id}, null: false
      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create unique_index(:policy_snapshots, [:content_hash])
  end
end
```

- [ ] **Step 4: Implement policy schemas and context**

Create `apps/core/lib/maestro/policies/policy_document.ex`:

```elixir
defmodule Maestro.Policies.PolicyDocument do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "policy_documents" do
    field :name, :string
    field :scope_kind, Ecto.Enum,
      values: [:global, :group, :repository, :target, :pull_request, :run]

    field :scope_ref, :string
    field :source, Ecto.Enum, values: [:yaml, :ui]
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(document, attrs) do
    document
    |> cast(attrs, [:name, :scope_kind, :scope_ref, :source])
    |> validate_required([:name, :scope_kind, :source])
    |> validate_scope_ref()
    |> unique_constraint([:name, :scope_kind, :scope_ref, :source])
  end

  defp validate_scope_ref(changeset) do
    case get_field(changeset, :scope_kind) do
      :global -> put_change(changeset, :scope_ref, nil)
      nil -> changeset
      _scope -> validate_required(changeset, [:scope_ref])
    end
  end
end
```

Create `apps/core/lib/maestro/policies/policy_version.ex`:

```elixir
defmodule Maestro.Policies.PolicyVersion do
  use Ecto.Schema
  import Ecto.Changeset

  alias Maestro.Policies.PolicyDocument

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "policy_versions" do
    belongs_to :document, PolicyDocument
    field :version, :integer
    field :content, :map
    field :content_hash, :string
    field :status, Ecto.Enum, values: [:candidate, :active, :invalid, :superseded]
    field :validation_errors, :map
    field :activated_at, :utc_datetime_usec
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(version, attrs) do
    version
    |> cast(attrs, [
      :document_id,
      :version,
      :content,
      :content_hash,
      :status,
      :validation_errors,
      :activated_at
    ])
    |> validate_required([:document_id, :version, :content, :content_hash, :status])
    |> unique_constraint([:document_id, :version])
  end
end
```

Create `apps/core/lib/maestro/policies/policy_snapshot.ex`:

```elixir
defmodule Maestro.Policies.PolicySnapshot do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "policy_snapshots" do
    field :content, :map
    field :content_hash, :string
    field :source_version_ids, {:array, :binary_id}
    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  def changeset(snapshot, attrs) do
    snapshot
    |> cast(attrs, [:content, :content_hash, :source_version_ids])
    |> validate_required([:content, :content_hash, :source_version_ids])
    |> unique_constraint(:content_hash)
  end
end
```

Create `apps/core/lib/maestro/policies.ex`:

```elixir
defmodule Maestro.Policies do
  import Ecto.Query

  alias Ecto.Multi
  alias Maestro.Policies.{Decoder, PolicyDocument, PolicyVersion}
  alias Maestro.Repo

  def create_document(attrs) do
    %PolicyDocument{}
    |> PolicyDocument.changeset(attrs)
    |> Repo.insert()
  end

  def get_version!(id), do: Repo.get!(PolicyVersion, id)

  def add_version(document, content) do
    next_version =
      from(version in PolicyVersion,
        where: version.document_id == ^document.id,
        select: coalesce(max(version.version), 0)
      )
      |> Repo.one()
      |> Kernel.+(1)

    hash = hash_content(content)

    case Decoder.decode(content) do
      {:ok, _policy} ->
        %PolicyVersion{}
        |> PolicyVersion.changeset(%{
          document_id: document.id,
          version: next_version,
          content: content,
          content_hash: hash,
          status: :candidate
        })
        |> Repo.insert()

      {:error, errors} ->
        {:ok, invalid} =
          %PolicyVersion{}
          |> PolicyVersion.changeset(%{
            document_id: document.id,
            version: next_version,
            content: content,
            content_hash: hash,
            status: :invalid,
            validation_errors: stringify_keys(errors)
          })
          |> Repo.insert()

        {:error, invalid}
    end
  end

  def activate_version(version_id) do
    now = DateTime.utc_now()
    version = get_version!(version_id)

    Multi.new()
    |> Multi.update_all(
      :supersede,
      from(candidate in PolicyVersion,
        where:
          candidate.document_id == ^version.document_id and candidate.status == :active
      ),
      set: [status: :superseded, updated_at: now]
    )
    |> Multi.update(
      :active,
      PolicyVersion.changeset(version, %{status: :active, activated_at: now})
    )
    |> Repo.transaction()
    |> case do
      {:ok, %{active: active}} -> {:ok, active}
      {:error, _step, reason, _changes} -> {:error, reason}
    end
  end

  def hash_content(content) do
    content
    |> canonicalize()
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp canonicalize(value) when is_map(value) do
    value
    |> Enum.map(fn {key, nested} -> {to_string(key), canonicalize(nested)} end)
    |> Enum.sort_by(&elem(&1, 0))
    |> Map.new()
  end

  defp canonicalize(value) when is_list(value), do: Enum.map(value, &canonicalize/1)
  defp canonicalize(value), do: value

  defp stringify_keys(map) do
    Map.new(map, fn {key, value} -> {to_string(key), value} end)
  end
end
```

- [ ] **Step 5: Migrate and run persistence tests**

Run:

```bash
cd apps/core
mix ecto.migrate
mix test test/maestro/policies/persistence_test.exs
```

Expected: PASS with 2 tests and 0 failures.

- [ ] **Step 6: Commit**

```bash
git add apps/core/priv/repo/migrations/20260709110100_create_policy_records.exs \
  apps/core/lib/maestro/policies \
  apps/core/lib/maestro/policies.ex \
  apps/core/test/maestro/policies/persistence_test.exs
git commit -m "feat: version policy configuration"
```

### Task 5: Implement Explicit Merge Strategies

**Files:**
- Create: `apps/core/lib/maestro/policies/merge_registry.ex`
- Create: `apps/core/lib/maestro/policies/merger.ex`
- Test: `apps/core/test/maestro/policies/merger_test.exs`

- [ ] **Step 1: Write failing merge tests**

Create `apps/core/test/maestro/policies/merger_test.exs`:

```elixir
defmodule Maestro.Policies.MergerTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Maestro.Policies.{EffectivePolicy, Merger}

  test "security and effect denials cannot be weakened" do
    base = EffectivePolicy.defaults()
    denied = %{base | submit_review: :disabled, allow_sensitive_context: false}
    weaker = %{base | submit_review: :approval_required, allow_sensitive_context: true}

    merged = Merger.merge(denied, weaker)

    assert merged.submit_review == :disabled
    refute merged.allow_sensitive_context
  end

  test "uses stricter thresholds and smaller comment limits" do
    base = %{EffectivePolicy.defaults() | severity_threshold: :medium, max_comments: 8}
    overlay = %{EffectivePolicy.defaults() | severity_threshold: :high, max_comments: 4}

    merged = Merger.merge(base, overlay)

    assert merged.severity_threshold == :high
    assert merged.max_comments == 4
  end

  test "redaction lists accumulate so narrower scopes cannot remove protections" do
    base = EffectivePolicy.defaults()
    overlay = put_in(base.redaction.personal_identifiers, ["jane.doe@example.com"])

    merged = Merger.merge(base, overlay)

    assert merged.redaction.env_file_globs == [".env", ".env.*"]
    assert merged.redaction.personal_identifiers == ["jane.doe@example.com"]
  end

  property "merging the same policy is idempotent" do
    check all max_comments <- positive_integer() do
      policy = %{EffectivePolicy.defaults() | max_comments: max_comments}
      assert Merger.merge(policy, policy) == policy
    end
  end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run:

```bash
cd apps/core
mix test test/maestro/policies/merger_test.exs
```

Expected: FAIL because `Merger` is undefined.

- [ ] **Step 3: Declare every field strategy**

Create `apps/core/lib/maestro/policies/merge_registry.ex`:

```elixir
defmodule Maestro.Policies.MergeRegistry do
  @strategies %{
    review_enabled: :deny_wins,
    severity_threshold: :maximum_wins,
    max_comments: :minimum_wins,
    ignored_paths: :append_unique,
    analyzers: :analyzer_maximum,
    submit_review: :effect_deny_wins,
    allow_sensitive_context: :false_wins,
    redaction: :redaction_union
  }

  def strategy!(field), do: Map.fetch!(@strategies, field)
  def fields, do: Map.keys(@strategies)
end
```

- [ ] **Step 4: Implement the merger**

Create `apps/core/lib/maestro/policies/merger.ex`:

```elixir
defmodule Maestro.Policies.Merger do
  alias Maestro.Policies.EffectivePolicy
  alias Maestro.Policies.EffectivePolicy.{Analyzers, Redaction}
  alias Maestro.Policies.MergeRegistry

  @severity_rank %{nit: 0, low: 1, medium: 2, high: 3, blocker: 4}
  @analyzer_rank %{disabled: 0, advisory: 1, required: 2}

  def merge(%EffectivePolicy{} = base, %EffectivePolicy{} = overlay) do
    values =
      MergeRegistry.fields()
      |> Enum.map(fn field ->
        strategy = MergeRegistry.strategy!(field)
        value = merge_value(strategy, Map.fetch!(base, field), Map.fetch!(overlay, field))
        {field, value}
      end)
      |> Map.new()

    struct!(EffectivePolicy, values)
  end

  defp merge_value(:deny_wins, left, right), do: left and right
  defp merge_value(:false_wins, left, right), do: left and right
  defp merge_value(:minimum_wins, left, right), do: min(left, right)
  defp merge_value(:append_unique, left, right), do: Enum.uniq(left ++ right)

  defp merge_value(:maximum_wins, left, right) do
    Enum.max_by([left, right], &Map.fetch!(@severity_rank, &1))
  end

  defp merge_value(:effect_deny_wins, :disabled, _right), do: :disabled
  defp merge_value(:effect_deny_wins, _left, :disabled), do: :disabled
  defp merge_value(:effect_deny_wins, _left, _right), do: :approval_required

  defp merge_value(:analyzer_maximum, left, right) do
    %Analyzers{
      correctness: analyzer_max(left.correctness, right.correctness),
      security: analyzer_max(left.security, right.security),
      tests: analyzer_max(left.tests, right.tests),
      maintainability: analyzer_max(left.maintainability, right.maintainability),
      architecture: analyzer_max(left.architecture, right.architecture)
    }
  end

  defp merge_value(:redaction_union, left, right) do
    %Redaction{
      private_path_patterns: Enum.uniq(left.private_path_patterns ++ right.private_path_patterns),
      personal_identifiers: Enum.uniq(left.personal_identifiers ++ right.personal_identifiers),
      env_file_globs: Enum.uniq(left.env_file_globs ++ right.env_file_globs)
    }
  end

  defp analyzer_max(left, right) do
    Enum.max_by([left, right], &Map.fetch!(@analyzer_rank, &1))
  end
end
```

- [ ] **Step 5: Run the merge tests**

Run:

```bash
cd apps/core
mix test test/maestro/policies/merger_test.exs
```

Expected: PASS with examples and the property test.

- [ ] **Step 6: Commit**

```bash
git add apps/core/lib/maestro/policies/merge_registry.ex \
  apps/core/lib/maestro/policies/merger.ex \
  apps/core/test/maestro/policies/merger_test.exs
git commit -m "feat: resolve policy fields deterministically"
```

### Task 6: Load YAML Policies Transactionally

**Files:**
- Create: `config/policies/default.yaml`
- Create: `apps/core/lib/maestro/policies/yaml_loader.ex`
- Test: `apps/core/test/maestro/policies/yaml_loader_test.exs`

- [ ] **Step 1: Write failing loader tests**

Create `apps/core/test/maestro/policies/yaml_loader_test.exs`:

```elixir
defmodule Maestro.Policies.YamlLoaderTest do
  use Maestro.DataCase, async: true

  alias Maestro.Policies.YamlLoader

  @tag :tmp_dir
  test "loads and activates a valid global policy", %{tmp_dir: tmp_dir} do
    path = Path.join(tmp_dir, "global.yaml")

    File.write!(path, """
    schema_version: 1
    name: global
    scope:
      kind: global
    rules:
      max_comments: 6
    """)

    assert {:ok, version} = YamlLoader.load_file(path)
    assert version.status == :active
  end

  @tag :tmp_dir
  test "keeps the active version when a later file is invalid", %{tmp_dir: tmp_dir} do
    valid_path = Path.join(tmp_dir, "global.yaml")
    invalid_path = Path.join(tmp_dir, "invalid.yaml")

    File.write!(valid_path, """
    schema_version: 1
    name: global
    scope:
      kind: global
    rules:
      max_comments: 6
    """)

    File.write!(invalid_path, """
    schema_version: 1
    name: global
    scope:
      kind: global
    rules:
      unsupported: true
    """)

    assert {:ok, active} = YamlLoader.load_file(valid_path)
    assert {:error, _invalid} = YamlLoader.load_file(invalid_path)
    assert YamlLoader.active_version(active.document_id).id == active.id
  end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run:

```bash
cd apps/core
mix test test/maestro/policies/yaml_loader_test.exs
```

Expected: FAIL because `YamlLoader` is undefined.

- [ ] **Step 3: Create the shipped default policy**

Create `config/policies/default.yaml`:

```yaml
schema_version: 1
name: default
scope:
  kind: global
rules:
  review_enabled: true
  severity_threshold: medium
  max_comments: 8
  ignored_paths:
    - dist/**
    - generated/**
  analyzers:
    correctness: required
    security: required
    tests: required
    maintainability: advisory
    architecture: advisory
  submit_review: approval_required
  allow_sensitive_context: false
  redaction:
    private_path_patterns:
      - "^\\.env"
      - "^config/credentials"
      - "^internal/secret/"
    personal_identifiers: []
    env_file_globs:
      - ".env"
      - ".env.*"
```

- [ ] **Step 4: Implement the loader**

Create `apps/core/lib/maestro/policies/yaml_loader.ex`:

```elixir
defmodule Maestro.Policies.YamlLoader do
  import Ecto.Query

  alias Maestro.Policies
  alias Maestro.Policies.PolicyVersion
  alias Maestro.Repo

  def load_file(path) do
    with {:ok, raw} <- YamlElixir.read_from_file(path),
         :ok <- validate_envelope(raw),
         {:ok, document} <- find_or_create_document(raw),
         {:ok, candidate} <- Policies.add_version(document, Map.fetch!(raw, "rules")),
         {:ok, active} <- Policies.activate_version(candidate.id) do
      {:ok, active}
    end
  end

  def active_version(document_id) do
    from(version in PolicyVersion,
      where: version.document_id == ^document_id and version.status == :active
    )
    |> Repo.one()
  end

  defp validate_envelope(%{
         "schema_version" => 1,
         "name" => name,
         "scope" => %{"kind" => kind},
         "rules" => rules
       })
       when is_binary(name) and is_binary(kind) and is_map(rules),
       do: :ok

  defp validate_envelope(_raw), do: {:error, :invalid_policy_envelope}

  defp find_or_create_document(raw) do
    scope = Map.fetch!(raw, "scope")
    scope_kind = parse_scope!(Map.fetch!(scope, "kind"))
    scope_ref = Map.get(scope, "ref")
    name = Map.fetch!(raw, "name")

    case Repo.get_by(Maestro.Policies.PolicyDocument,
           name: name,
           scope_kind: scope_kind,
           scope_ref: scope_ref,
           source: :yaml
         ) do
      nil ->
        Policies.create_document(%{
          name: name,
          scope_kind: scope_kind,
          scope_ref: scope_ref,
          source: :yaml
        })

      document ->
        {:ok, document}
    end
  end

  defp parse_scope!("global"), do: :global
  defp parse_scope!("group"), do: :group
  defp parse_scope!("repository"), do: :repository
  defp parse_scope!("target"), do: :target
  defp parse_scope!("pull_request"), do: :pull_request
  defp parse_scope!("run"), do: :run
end
```

- [ ] **Step 5: Run loader tests**

Run:

```bash
cd apps/core
mix test test/maestro/policies/yaml_loader_test.exs
```

Expected: PASS with 2 tests and 0 failures.

- [ ] **Step 6: Commit**

```bash
git add config/policies/default.yaml \
  apps/core/lib/maestro/policies/yaml_loader.ex \
  apps/core/test/maestro/policies/yaml_loader_test.exs
git commit -m "feat: load versioned YAML policies"
```

### Task 7: Resolve Scope Order and Persist Immutable Snapshots

**Files:**
- Create: `apps/core/lib/maestro/policies/resolver.ex`
- Modify: `apps/core/lib/maestro/policies.ex`
- Test: `apps/core/test/maestro/policies/resolver_test.exs`

- [ ] **Step 1: Write failing resolution tests**

Create `apps/core/test/maestro/policies/resolver_test.exs`:

```elixir
defmodule Maestro.Policies.ResolverTest do
  use Maestro.DataCase, async: true

  alias Maestro.Policies.{EffectivePolicy, Resolver}

  test "applies YAML before UI and groups from low to high priority" do
    layers = [
      %{scope_rank: 0, group_priority: nil, source_rank: 0, policy: EffectivePolicy.defaults()},
      %{
        scope_rank: 2,
        group_priority: 10,
        source_rank: 0,
        policy: %{EffectivePolicy.defaults() | max_comments: 6}
      },
      %{
        scope_rank: 2,
        group_priority: 20,
        source_rank: 0,
        policy: %{EffectivePolicy.defaults() | max_comments: 4}
      },
      %{
        scope_rank: 3,
        group_priority: nil,
        source_rank: 1,
        policy: %{EffectivePolicy.defaults() | ignored_paths: ["vendor/**"]}
      }
    ]

    resolved = Resolver.resolve_layers(layers)

    assert resolved.max_comments == 4
    assert resolved.ignored_paths == ["vendor/**"]
  end

  test "returns the same hash for the same layers" do
    layers = [
      %{scope_rank: 0, group_priority: nil, source_rank: 0, policy: EffectivePolicy.defaults()}
    ]

    assert Resolver.snapshot(layers).content_hash == Resolver.snapshot(layers).content_hash
  end

  test "applies pull request before run override" do
    defaults = EffectivePolicy.defaults()

    layers = [
      %{scope_rank: 5, group_priority: nil, source_rank: 0, policy: %{defaults | max_comments: 5}},
      %{scope_rank: 6, group_priority: nil, source_rank: 1, policy: %{defaults | max_comments: 2}}
    ]

    assert Resolver.resolve_layers(layers).max_comments == 2
  end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run:

```bash
cd apps/core
mix test test/maestro/policies/resolver_test.exs
```

Expected: FAIL because `Resolver` is undefined.

- [ ] **Step 3: Implement ordering and snapshot creation**

Create `apps/core/lib/maestro/policies/resolver.ex`:

```elixir
defmodule Maestro.Policies.Resolver do
  alias Maestro.Policies
  alias Maestro.Policies.{EffectivePolicy, Merger, PolicySnapshot}
  alias Maestro.Repo

  def resolve_layers(layers) do
    layers
    |> Enum.sort_by(fn layer ->
      {layer.scope_rank, layer.group_priority || 0, layer.source_rank}
    end)
    |> Enum.reduce(EffectivePolicy.defaults(), fn layer, effective ->
      Merger.merge(effective, layer.policy)
    end)
  end

  def snapshot(layers) do
    effective = resolve_layers(layers)
    content = to_content(effective)
    source_version_ids = Enum.map(layers, &Map.get(&1, :version_id)) |> Enum.reject(&is_nil/1)
    hash = Policies.hash_content(content)

    %PolicySnapshot{
      content: content,
      content_hash: hash,
      source_version_ids: source_version_ids
    }
  end

  def persist_snapshot(layers) do
    candidate = snapshot(layers)

    %PolicySnapshot{}
    |> PolicySnapshot.changeset(Map.from_struct(candidate))
    |> Repo.insert(
      on_conflict: :nothing,
      conflict_target: :content_hash,
      returning: true
    )
  end

  def to_content(policy) do
    %{
      "review_enabled" => policy.review_enabled,
      "severity_threshold" => Atom.to_string(policy.severity_threshold),
      "max_comments" => policy.max_comments,
      "ignored_paths" => policy.ignored_paths,
      "analyzers" => %{
        "correctness" => Atom.to_string(policy.analyzers.correctness),
        "security" => Atom.to_string(policy.analyzers.security),
        "tests" => Atom.to_string(policy.analyzers.tests),
        "maintainability" => Atom.to_string(policy.analyzers.maintainability),
        "architecture" => Atom.to_string(policy.analyzers.architecture)
      },
      "submit_review" => Atom.to_string(policy.submit_review),
      "allow_sensitive_context" => policy.allow_sensitive_context,
      "redaction" => %{
        "private_path_patterns" => policy.redaction.private_path_patterns,
        "personal_identifiers" => policy.redaction.personal_identifiers,
        "env_file_globs" => policy.redaction.env_file_globs
      }
    }
  end
end
```

- [ ] **Step 4: Add a query that builds layers for a repository**

Add to `apps/core/lib/maestro/policies.ex`:

```elixir
def active_versions_for_repository(
      repository_id,
      target_branch,
      pull_request_id,
      run_id
    ) do
  group_refs =
    repository_id
    |> Maestro.Repositories.ordered_groups()
    |> Enum.map(fn {_priority, group} -> group.id end)

  from(version in PolicyVersion,
    join: document in assoc(version, :document),
    where: version.status == :active,
    where:
      document.scope_kind == :global or
        (document.scope_kind == :group and document.scope_ref in ^group_refs) or
        (document.scope_kind == :repository and document.scope_ref == ^repository_id) or
        (document.scope_kind == :target and document.scope_ref == ^target_branch) or
        (document.scope_kind == :pull_request and document.scope_ref == ^pull_request_id) or
        (document.scope_kind == :run and document.scope_ref == ^run_id),
    preload: [document: document]
  )
  |> Repo.all()
end
```

Add the alias and association to `PolicyDocument`:

```elixir
alias Maestro.Policies.PolicyVersion

has_many :versions, PolicyVersion, foreign_key: :document_id
```

`PolicyVersion` already defines `belongs_to :document, PolicyDocument`, so
`assoc/2` is valid in resolver queries.

- [ ] **Step 5: Run resolution tests**

Run:

```bash
cd apps/core
mix test test/maestro/policies/resolver_test.exs
```

Expected: PASS with 2 tests and 0 failures.

- [ ] **Step 6: Commit**

```bash
git add apps/core/lib/maestro/policies/resolver.ex \
  apps/core/lib/maestro/policies.ex \
  apps/core/lib/maestro/policies/policy_document.ex \
  apps/core/test/maestro/policies/resolver_test.exs
git commit -m "feat: snapshot effective repository policies"
```

### Task 8: Expose Configuration Through OpenAPI

**Files:**
- Create: configuration schemas and controllers listed in the file map
- Create: `apps/core/lib/maestro_web/controllers/changeset_json.ex`
- Modify: `apps/core/lib/maestro_web/api_spec.ex`
- Modify: `apps/core/lib/maestro_web/router.ex`
- Test: `apps/core/test/maestro_web/controllers/configuration_controller_test.exs`

- [ ] **Step 1: Write failing controller tests**

Create `apps/core/test/maestro_web/controllers/configuration_controller_test.exs`:

```elixir
defmodule MaestroWeb.ConfigurationControllerTest do
  use MaestroWeb.ConnCase, async: true

  test "creates and lists repositories", %{conn: conn} do
    create_conn =
      post(conn, "/api/v1/repositories", %{
        "provider" => "github",
        "external_id" => "R_1",
        "owner" => "octo",
        "name" => "maestro"
      })

    assert %{"data" => %{"canonical_name" => "octo/maestro"}} = json_response(create_conn, 201)

    list_conn = get(recycle(conn), "/api/v1/repositories")
    assert %{"data" => [%{"canonical_name" => "octo/maestro"}]} = json_response(list_conn, 200)
  end

  test "returns an effective policy explanation", %{conn: conn} do
    conn = get(conn, "/api/v1/policies/effective", %{"repository_id" => Ecto.UUID.generate()})

    assert %{"data" => %{"content_hash" => _, "layers" => _}} = json_response(conn, 200)
  end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run:

```bash
cd apps/core
mix test test/maestro_web/controllers/configuration_controller_test.exs
```

Expected: FAIL with 404 responses.

- [ ] **Step 3: Define OpenAPI schemas**

Create `apps/core/lib/maestro_web/schemas/configuration_schemas.ex`:

```elixir
defmodule MaestroWeb.Schemas.RepositoryResponse do
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "RepositoryResponse",
    type: :object,
    required: [:id, :provider, :canonical_name, :enabled],
    properties: %{
      id: %OpenApiSpex.Schema{type: :string, format: :uuid},
      provider: %OpenApiSpex.Schema{type: :string, enum: ["github"]},
      canonical_name: %OpenApiSpex.Schema{type: :string},
      enabled: %OpenApiSpex.Schema{type: :boolean}
    }
  })
end

defmodule MaestroWeb.Schemas.RedactionPolicy do
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "RedactionPolicy",
    type: :object,
    required: [:private_path_patterns, :personal_identifiers, :env_file_globs],
    properties: %{
      private_path_patterns: %OpenApiSpex.Schema{
        type: :array,
        items: %OpenApiSpex.Schema{type: :string}
      },
      personal_identifiers: %OpenApiSpex.Schema{
        type: :array,
        items: %OpenApiSpex.Schema{type: :string}
      },
      env_file_globs: %OpenApiSpex.Schema{
        type: :array,
        items: %OpenApiSpex.Schema{type: :string}
      }
    }
  })
end

defmodule MaestroWeb.Schemas.EffectivePolicyContent do
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "EffectivePolicyContent",
    type: :object,
    required: [:redaction],
    properties: %{
      redaction: MaestroWeb.Schemas.RedactionPolicy
    },
    additionalProperties: true
  })
end

defmodule MaestroWeb.Schemas.EffectivePolicyResponse do
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "EffectivePolicyResponse",
    type: :object,
    required: [:content_hash, :content, :layers],
    properties: %{
      content_hash: %OpenApiSpex.Schema{type: :string},
      content: MaestroWeb.Schemas.EffectivePolicyContent,
      layers: %OpenApiSpex.Schema{
        type: :array,
        items: %OpenApiSpex.Schema{type: :object, additionalProperties: true}
      }
    }
  })
end
```

- [ ] **Step 4: Implement repository controller and routes**

Create `apps/core/lib/maestro_web/controllers/changeset_json.ex`:

```elixir
defmodule MaestroWeb.ChangesetJSON do
  def error(%{changeset: changeset}) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, options} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        options |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
```

Create `apps/core/lib/maestro_web/controllers/repository_controller.ex`:

```elixir
defmodule MaestroWeb.RepositoryController do
  use MaestroWeb, :controller

  alias Maestro.Repositories

  def index(conn, _params) do
    data = Enum.map(Repositories.list_repositories(), &serialize/1)
    json(conn, %{data: data})
  end

  def create(conn, params) do
    case Repositories.create_repository(params) do
      {:ok, repository} ->
        conn
        |> put_status(:created)
        |> json(%{data: serialize(repository)})

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{errors: MaestroWeb.ChangesetJSON.error(%{changeset: changeset})})
    end
  end

  defp serialize(repository) do
    %{
      id: repository.id,
      provider: repository.provider,
      canonical_name: repository.canonical_name,
      enabled: repository.enabled
    }
  end
end
```

Add these query functions to `Maestro.Repositories`:

```elixir
def list_groups do
  Group
  |> order_by([group], asc: group.name)
  |> Repo.all()
end

def list_schedules do
  ScanSchedule
  |> order_by([schedule], asc: schedule.inserted_at)
  |> Repo.all()
end
```

Create `apps/core/lib/maestro_web/controllers/group_controller.ex`:

```elixir
defmodule MaestroWeb.GroupController do
  use MaestroWeb, :controller

  alias Maestro.Repositories

  def index(conn, _params) do
    data =
      Enum.map(Repositories.list_groups(), fn group ->
        %{id: group.id, name: group.name, description: group.description}
      end)

    json(conn, %{data: data})
  end

  def create(conn, params) do
    case Repositories.create_group(params) do
      {:ok, group} ->
        conn
        |> put_status(:created)
        |> json(%{data: %{id: group.id, name: group.name, description: group.description}})

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{errors: MaestroWeb.ChangesetJSON.error(%{changeset: changeset})})
    end
  end
end
```

Create `apps/core/lib/maestro_web/controllers/schedule_controller.ex`:

```elixir
defmodule MaestroWeb.ScheduleController do
  use MaestroWeb, :controller

  alias Maestro.Repositories

  def index(conn, _params) do
    data =
      Enum.map(Repositories.list_schedules(), fn schedule ->
        %{
          id: schedule.id,
          repository_id: schedule.repository_id,
          interval_seconds: schedule.interval_seconds,
          enabled: schedule.enabled
        }
      end)

    json(conn, %{data: data})
  end

  def create(conn, params) do
    case Repositories.create_schedule(params) do
      {:ok, schedule} ->
        conn
        |> put_status(:created)
        |> json(%{
          data: %{
            id: schedule.id,
            repository_id: schedule.repository_id,
            interval_seconds: schedule.interval_seconds,
            enabled: schedule.enabled
          }
        })

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{errors: MaestroWeb.ChangesetJSON.error(%{changeset: changeset})})
    end
  end
end
```

Add these explicit UI-overlay functions to `Maestro.Policies`:

```elixir
def list_documents do
  PolicyDocument
  |> order_by([document], asc: document.scope_kind, asc: document.name)
  |> Repo.all()
end

def create_ui_overlay(attrs, rules) do
  document_attrs = %{
    name: Map.fetch!(attrs, "name"),
    scope_kind: parse_scope_kind(Map.fetch!(attrs, "scope_kind")),
    scope_ref: Map.get(attrs, "scope_ref"),
    source: :ui
  }

  with {:ok, document} <- get_or_create_document(document_attrs),
       {:ok, candidate} <- add_version(document, rules),
       {:ok, active} <- activate_version(candidate.id) do
    {:ok, active}
  end
end

defp get_or_create_document(attrs) do
  case Repo.get_by(PolicyDocument,
         name: attrs.name,
         scope_kind: attrs.scope_kind,
         scope_ref: attrs.scope_ref,
         source: attrs.source
       ) do
    nil -> create_document(attrs)
    document -> {:ok, document}
  end
end

defp parse_scope_kind("global"), do: :global
defp parse_scope_kind("group"), do: :group
defp parse_scope_kind("repository"), do: :repository
defp parse_scope_kind("target"), do: :target
defp parse_scope_kind("pull_request"), do: :pull_request
defp parse_scope_kind("run"), do: :run

def explain_effective(repository_id, target_branch, pull_request_id, run_id) do
  group_priorities =
    repository_id
    |> Maestro.Repositories.ordered_groups()
    |> Map.new(fn {priority, group} -> {group.id, priority} end)

  layers =
    repository_id
    |> active_versions_for_repository(target_branch, pull_request_id, run_id)
    |> Enum.map(fn version ->
      {:ok, policy} = Decoder.decode(version.content)

      %{
        scope_rank: scope_rank(version.document.scope_kind),
        group_priority: Map.get(group_priorities, version.document.scope_ref),
        source_rank: source_rank(version.document.source),
        version_id: version.id,
        policy: policy,
        explanation: %{
          scope: Atom.to_string(version.document.scope_kind),
          source: Atom.to_string(version.document.source),
          version_id: version.id
        }
      }
    end)

  snapshot = Maestro.Policies.Resolver.snapshot(layers)

  %{
    content_hash: snapshot.content_hash,
    content: snapshot.content,
    layers: [
      %{scope: "built_in", source: "safe_defaults"}
      | Enum.map(layers, & &1.explanation)
    ]
  }
end

defp scope_rank(:global), do: 1
defp scope_rank(:group), do: 2
defp scope_rank(:repository), do: 3
defp scope_rank(:target), do: 4
defp scope_rank(:pull_request), do: 5
defp scope_rank(:run), do: 6

defp source_rank(:yaml), do: 0
defp source_rank(:ui), do: 1
```

Create `apps/core/lib/maestro_web/controllers/policy_controller.ex`:

```elixir
defmodule MaestroWeb.PolicyController do
  use MaestroWeb, :controller

  alias Maestro.Policies

  def index(conn, _params) do
    data =
      Enum.map(Policies.list_documents(), fn document ->
        %{
          id: document.id,
          name: document.name,
          scope_kind: document.scope_kind,
          scope_ref: document.scope_ref,
          source: document.source
        }
      end)

    json(conn, %{data: data})
  end

  def create(conn, %{"document" => document, "rules" => rules}) do
    case Policies.create_ui_overlay(document, rules) do
      {:ok, version} ->
        conn
        |> put_status(:created)
        |> json(%{data: %{id: version.id, status: version.status}})

      {:error, %Ecto.Changeset{} = changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{errors: MaestroWeb.ChangesetJSON.error(%{changeset: changeset})})

      {:error, invalid_version} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{errors: invalid_version.validation_errors})
    end
  end

  def effective(conn, params) do
    data =
      Policies.explain_effective(
        Map.fetch!(params, "repository_id"),
        Map.get(params, "target_branch", ""),
        Map.get(params, "pull_request_id", ""),
        Map.get(params, "run_id", "")
      )

    json(conn, %{data: data})
  end
end
```

Controllers call only `Maestro.Repositories` or `Maestro.Policies`; they MUST NOT call `Repo` directly.

Add to the authenticated `/api/v1` scope in `apps/core/lib/maestro_web/router.ex`:

```elixir
resources "/repositories", RepositoryController, only: [:index, :create]
resources "/groups", GroupController, only: [:index, :create]
resources "/schedules", ScheduleController, only: [:index, :create]
resources "/policies", PolicyController, only: [:index, :create]
get "/policies/effective", PolicyController, :effective
```

Add the operations and schemas to `MaestroWeb.ApiSpec` with operation IDs:

```text
listRepositories
createRepository
listGroups
createGroup
listSchedules
createSchedule
listPolicies
createPolicyOverlay
getEffectivePolicy
```

- [ ] **Step 5: Run controller and OpenAPI tests**

Run:

```bash
cd apps/core
mix test test/maestro_web/controllers/configuration_controller_test.exs
mix test test/maestro_web/openapi_test.exs
```

Expected: both test files pass and every configured route exists in the exported OpenAPI document.

- [ ] **Step 6: Regenerate TypeScript API types**

Run:

```bash
pnpm --dir apps/web generate:api
pnpm --dir apps/web typecheck
```

Expected: `apps/web/src/api/generated.ts` includes the nine operation IDs and TypeScript passes.

- [ ] **Step 7: Commit**

```bash
git add apps/core/lib/maestro_web/schemas/configuration_schemas.ex \
  apps/core/lib/maestro_web/controllers \
  apps/core/lib/maestro_web/api_spec.ex \
  apps/core/lib/maestro_web/router.ex \
  apps/core/test/maestro_web/controllers/configuration_controller_test.exs \
  apps/web/src/api/generated.ts
git commit -m "feat: expose repository policy configuration"
```

### Task 9: Add Strict Frontend Configuration Decoders

**Files:**
- Create: `apps/web/src/api/configuration.ts`
- Create: `apps/web/src/api/configuration.test.ts`

- [ ] **Step 1: Write failing decoder and API tests**

Create `apps/web/src/api/configuration.test.ts`:

```typescript
import { describe, expect, it, vi } from "vitest";

import { decodeRepositoryList, fetchRepositories } from "./configuration";

describe("repository configuration API", () => {
  it("rejects malformed repository responses", () => {
    expect(() => decodeRepositoryList({ data: [{ enabled: true }] })).toThrow(
      "Repository response did not match the API contract",
    );
  });

  it("returns decoded repositories", async () => {
    const fetcher = vi.fn().mockResolvedValue({
      data: [
        {
          id: "6d36ccda-8a24-4f6f-9dc9-133c641ce00a",
          provider: "github",
          canonical_name: "octo/maestro",
          enabled: true,
        },
      ],
    });

    await expect(fetchRepositories(fetcher)).resolves.toHaveLength(1);
  });
});
```

- [ ] **Step 2: Run the tests to verify they fail**

Run:

```bash
pnpm --dir apps/web test --run src/api/configuration.test.ts
```

Expected: FAIL because `configuration.ts` does not exist.

- [ ] **Step 3: Implement explicit runtime narrowing**

Create `apps/web/src/api/configuration.ts`:

```typescript
import { apiGet } from "./client";

export interface RepositorySummary {
  readonly id: string;
  readonly provider: "github";
  readonly canonicalName: string;
  readonly enabled: boolean;
}

export interface EffectivePolicySummary {
  readonly contentHash: string;
  readonly layers: readonly string[];
}

type FetchJson = (path: string) => Promise<unknown>;

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null;
}

function decodeRepository(value: unknown): RepositorySummary | null {
  if (!isRecord(value)) {
    return null;
  }

  const id = value.id;
  const provider = value.provider;
  const canonicalName = value.canonical_name;
  const enabled = value.enabled;

  if (typeof id !== "string" || provider !== "github") {
    return null;
  }

  if (typeof canonicalName !== "string" || typeof enabled !== "boolean") {
    return null;
  }

  return { id, provider, canonicalName, enabled };
}

export function decodeRepositoryList(value: unknown): readonly RepositorySummary[] {
  if (!isRecord(value) || !Array.isArray(value.data)) {
    throw new Error("Repository response did not match the API contract");
  }

  const repositories = value.data.map(decodeRepository);

  if (repositories.some((repository) => repository === null)) {
    throw new Error("Repository response did not match the API contract");
  }

  return repositories.filter((repository): repository is RepositorySummary => repository !== null);
}

export async function fetchRepositories(
  fetchJson: FetchJson = apiGet,
): Promise<readonly RepositorySummary[]> {
  const response: unknown = await fetchJson("/api/v1/repositories");
  return decodeRepositoryList(response);
}

export async function fetchEffectivePolicy(
  repositoryId: string,
): Promise<EffectivePolicySummary> {
  const response: unknown = await apiGet("/api/v1/policies/effective", {
    query: { repository_id: repositoryId },
  });

  if (!isRecord(response) || !isRecord(response.data)) {
    throw new Error("Effective policy response did not match the API contract");
  }

  const contentHash = response.data.content_hash;
  const layers = response.data.layers;

  if (
    typeof contentHash !== "string" ||
    !Array.isArray(layers) ||
    !layers.every((layer) => typeof layer === "string")
  ) {
    throw new Error("Effective policy response did not match the API contract");
  }

  return { contentHash, layers };
}
```

- [ ] **Step 4: Run tests and type checking**

Run:

```bash
pnpm --dir apps/web test --run src/api/configuration.test.ts
pnpm --dir apps/web typecheck
```

Expected: both commands pass with no assertions, `any`, or un-narrowed `unknown`.

- [ ] **Step 5: Commit**

```bash
git add apps/web/src/api/configuration.ts apps/web/src/api/configuration.test.ts
git commit -m "feat: decode configuration API responses"
```

### Task 10: Build Repository and Policy Configuration Screens

**Files:**
- Create: `apps/web/src/features/configuration/ConfigurationPage.tsx`
- Create: `apps/web/src/features/configuration/ConfigurationPage.test.tsx`
- Create: `apps/web/src/features/configuration/EffectivePolicyPanel.tsx`
- Modify: `apps/web/src/App.tsx`

- [ ] **Step 1: Write the failing page test**

Create `apps/web/src/features/configuration/ConfigurationPage.test.tsx`:

```typescript
import { render, screen } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import { ConfigurationPage } from "./ConfigurationPage";

describe("ConfigurationPage", () => {
  it("shows repositories and the effective policy hash", async () => {
    render(
      <ConfigurationPage
        loadRepositories={async () => [
          {
            id: "6d36ccda-8a24-4f6f-9dc9-133c641ce00a",
            provider: "github",
            canonicalName: "octo/maestro",
            enabled: true,
          },
        ]}
        loadEffectivePolicy={async () => ({
          contentHash: "abc123",
          layers: ["global", "repository"],
        })}
      />,
    );

    expect(await screen.findByText("octo/maestro")).toBeVisible();
    expect(await screen.findByText("abc123")).toBeVisible();
  });
});
```

- [ ] **Step 2: Run the test to verify it fails**

Run:

```bash
pnpm --dir apps/web test --run src/features/configuration/ConfigurationPage.test.tsx
```

Expected: FAIL because `ConfigurationPage` is undefined.

- [ ] **Step 3: Implement the effective-policy panel**

Create `apps/web/src/features/configuration/EffectivePolicyPanel.tsx`:

```tsx
interface EffectivePolicyPanelProps {
  readonly contentHash: string;
  readonly layers: readonly string[];
}

export function EffectivePolicyPanel({
  contentHash,
  layers,
}: EffectivePolicyPanelProps) {
  return (
    <section aria-labelledby="effective-policy-title">
      <h2 id="effective-policy-title">Effective policy</h2>
      <p>
        Snapshot hash: <code>{contentHash}</code>
      </p>
      <ol>
        {layers.map((layer) => (
          <li key={layer}>{layer}</li>
        ))}
      </ol>
    </section>
  );
}
```

- [ ] **Step 4: Implement the page**

Create `apps/web/src/features/configuration/ConfigurationPage.tsx`:

```tsx
import { useEffect, useState } from "react";

import type { EffectivePolicySummary, RepositorySummary } from "../../api/configuration";
import { EffectivePolicyPanel } from "./EffectivePolicyPanel";

interface ConfigurationPageProps {
  readonly loadRepositories: () => Promise<readonly RepositorySummary[]>;
  readonly loadEffectivePolicy: (repositoryId: string) => Promise<EffectivePolicySummary>;
}

interface LoadedConfiguration {
  readonly repositories: readonly RepositorySummary[];
  readonly effectivePolicy: EffectivePolicySummary;
}

export function ConfigurationPage({
  loadRepositories,
  loadEffectivePolicy,
}: ConfigurationPageProps) {
  const [configuration, setConfiguration] = useState<LoadedConfiguration | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const load = async () => {
      try {
        const repositories = await loadRepositories();
        const firstRepository = repositories[0];

        if (firstRepository === undefined) {
          throw new Error("Configure a repository before resolving policy");
        }

        const effectivePolicy = await loadEffectivePolicy(firstRepository.id);
        setConfiguration({ repositories, effectivePolicy });
      } catch (loadError: unknown) {
        const message =
          loadError instanceof Error ? loadError.message : "Configuration could not be loaded";
        setError(message);
      }
    };

    void load();
  }, [loadEffectivePolicy, loadRepositories]);

  if (error !== null) {
    return <p role="alert">{error}</p>;
  }

  if (configuration === null) {
    return <p>Loading configuration…</p>;
  }

  return (
    <main>
      <h1>Repository configuration</h1>
      <ul>
        {configuration.repositories.map((repository) => (
          <li key={repository.id}>{repository.canonicalName}</li>
        ))}
      </ul>
      <EffectivePolicyPanel
        contentHash={configuration.effectivePolicy.contentHash}
        layers={configuration.effectivePolicy.layers}
      />
    </main>
  );
}
```

Wire `ConfigurationPage` into `apps/web/src/App.tsx` using the existing navigation pattern from Plan 1. Pass API functions imported at the top of the module; do not invoke `fetch` inside the component.

- [ ] **Step 5: Run frontend tests**

Run:

```bash
pnpm --dir apps/web test --run src/features/configuration/ConfigurationPage.test.tsx
pnpm --dir apps/web typecheck
```

Expected: tests and strict type checking pass.

- [ ] **Step 6: Commit**

```bash
git add apps/web/src/features/configuration apps/web/src/App.tsx
git commit -m "feat: add repository policy configuration UI"
```

### Task 11: Add Group, Schedule, and Policy Editors

**Files:**
- Create: `apps/web/src/features/configuration/GroupScheduleEditor.tsx`
- Create: `apps/web/src/features/configuration/PolicyEditor.tsx`
- Create: `apps/web/src/features/configuration/ConfigurationEditors.test.tsx`
- Modify: `apps/web/src/features/configuration/ConfigurationPage.tsx`
- Modify: `apps/web/src/api/configuration.ts`

- [ ] **Step 1: Write failing accessible editor tests**

```tsx
import { fireEvent, render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";

import { GroupScheduleEditor } from "./GroupScheduleEditor";
import { PolicyEditor } from "./PolicyEditor";

describe("configuration editors", () => {
  it("creates a group membership with a unique integer priority", async () => {
    const save = vi.fn().mockResolvedValue(undefined);
    render(<GroupScheduleEditor repositoryId="repo-1" onSave={save} />);

    fireEvent.change(screen.getByLabelText("Group name"), { target: { value: "security" } });
    fireEvent.change(screen.getByLabelText("Priority"), { target: { value: "20" } });
    fireEvent.change(screen.getByLabelText("Scan interval seconds"), {
      target: { value: "900" },
    });
    fireEvent.click(screen.getByRole("button", { name: "Save group and schedule" }));

    expect(save).toHaveBeenCalledWith({
      repositoryId: "repo-1",
      groupName: "security",
      priority: 20,
      intervalSeconds: 900,
    });
  });

  it("submits a UI policy overlay for an explicit scope", async () => {
    const save = vi.fn().mockResolvedValue(undefined);
    render(<PolicyEditor onSave={save} />);

    fireEvent.change(screen.getByLabelText("Scope"), { target: { value: "repository" } });
    fireEvent.change(screen.getByLabelText("Scope reference"), { target: { value: "repo-1" } });
    fireEvent.change(screen.getByLabelText("Maximum comments"), { target: { value: "4" } });
    fireEvent.click(screen.getByRole("button", { name: "Save policy overlay" }));

    expect(save).toHaveBeenCalledWith({
      scopeKind: "repository",
      scopeRef: "repo-1",
      maxComments: 4,
    });
  });
});
```

- [ ] **Step 2: Run tests and verify failure**

Run:

```bash
pnpm --dir apps/web test --run src/features/configuration/ConfigurationEditors.test.tsx
```

Expected: FAIL because both editors are undefined.

- [ ] **Step 3: Implement immutable editor state**

Create `GroupScheduleEditor.tsx` with three controlled fields and this submit
contract:

```tsx
interface GroupScheduleInput {
  readonly repositoryId: string;
  readonly groupName: string;
  readonly priority: number;
  readonly intervalSeconds: number;
}

interface GroupScheduleEditorProps {
  readonly repositoryId: string;
  readonly onSave: (input: GroupScheduleInput) => Promise<void>;
}
```

Create `PolicyEditor.tsx` with an exhaustive scope selector:

```tsx
type PolicyScope = "global" | "group" | "repository" | "target" | "pull_request" | "run";

interface PolicyOverlayInput {
  readonly scopeKind: PolicyScope;
  readonly scopeRef: string;
  readonly maxComments: number;
}

interface PolicyEditorProps {
  readonly onSave: (input: PolicyOverlayInput) => Promise<void>;
}
```

Both components validate positive integer fields before calling `onSave`, show
validation errors with `role="alert"`, and keep imports at the top of each file.
`configuration.ts` implements `createGroup`, `createMembership`,
`createSchedule`, and `createPolicyOverlay` through the generated OpenAPI
operations and runtime-decodes non-2xx errors.

- [ ] **Step 4: Integrate editors beside the effective-policy inspector**

Render both editors from `ConfigurationPage`. After any successful mutation,
refetch repositories and effective policy so the explanation displays the new
UI layer and content hash.

- [ ] **Step 5: Run frontend verification**

Run:

```bash
pnpm --dir apps/web test --run src/features/configuration
pnpm --dir apps/web typecheck
```

Expected: all configuration tests and strict TypeScript pass.

- [ ] **Step 6: Commit**

```bash
git add apps/web/src/features/configuration apps/web/src/api/configuration.ts
git commit -m "feat: edit groups schedules and policy overlays"
```

### Task 12: Verify Determinism and the Complete Configuration Slice

**Files:**
- Modify only files that fail verification

- [ ] **Step 1: Run policy tests repeatedly with the same seed**

Run:

```bash
cd apps/core
mix test test/maestro/policies --seed 100
mix test test/maestro/policies --seed 100
```

Expected: both runs pass with identical effective-policy hashes.

- [ ] **Step 2: Run repository and controller tests**

Run:

```bash
cd apps/core
mix test test/maestro/repositories_test.exs \
  test/maestro_web/controllers/configuration_controller_test.exs
```

Expected: PASS with 0 failures.

- [ ] **Step 3: Run all root checks**

Run:

```bash
just format-check
just lint
just typecheck
just test
just build
```

Expected: every command exits successfully.

- [ ] **Step 4: Confirm the user-visible slice**

Run:

```bash
just dev
```

Expected:

- the local UI lists configured repositories;
- group priorities reject duplicates;
- schedules reject non-positive intervals;
- a valid YAML file becomes active;
- an invalid YAML or UI version remains visible but does not replace the active version;
- the effective-policy panel shows ordered layers and a stable content hash.

- [ ] **Step 5: Commit verification-only corrections if required**

If verification changed files:

```bash
git add apps/core apps/web config/policies
git commit -m "fix: complete policy configuration verification"
```

If no files changed, do not create an empty commit.

## Plan 2 Completion Criteria

- Repositories, groups, memberships, and schedules are durable SQLite records.
- Group priorities are unique and ordered deterministically per repository.
- Every policy field has a strict type and explicit merge strategy.
- YAML and UI versions are immutable; invalid candidates never replace active policy.
- Scope order is global, ordered groups, repository, target, pull request, then run.
- YAML precedes UI within a scope.
- Security and effect denials cannot be weakened.
- Effective snapshots include source version IDs and stable SHA-256 hashes.
- OpenAPI and generated TypeScript types cover configuration endpoints.
- React displays repository configuration and the effective-policy explanation.
- Unit, property, API, frontend, and root verification commands pass.
