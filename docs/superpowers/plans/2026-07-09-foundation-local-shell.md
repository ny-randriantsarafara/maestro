# Foundation Local Shell Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Scaffold the polyglot Maestro repository with a Phoenix/SQLite JSON API, a strict-TypeScript React shell, localhost session bootstrap, OpenAPI-driven frontend types, and root verification commands that prove the stack works end-to-end on loopback.

**Architecture:** One Elixir OTP application in `apps/core` owns persistence, session security, and the versioned JSON API. One React/Vite application in `apps/web` compiles into `apps/core/priv/static` and is served by Phoenix as a single-page app. `Maestro.RuntimePaths` resolves the per-user data directory before Ecto starts. OpenAPI is authored in Elixir and exported to JSON for `openapi-typescript` generation in the React workspace.

**Tech Stack:** Elixir, Phoenix (API-only generator), Ecto SQLite3, React, strict TypeScript, Vite, Vitest, Testing Library, pnpm workspaces, mise, just, OpenApiSpex, openapi-typescript.

## Documentation and Artifact Disposition

- **Temporary artifacts:** `docs/superpowers/plans/2026-07-09-foundation-local-shell.md`, `docs/superpowers/plans/2026-07-09-ai-review-platform-mvp-roadmap.md`, `docs/superpowers/specs/2026-07-09-ai-review-platform-mvp-design.md`
- **Promote if validated:** `README.md` (local setup, bootstrap URL flow, root `just` commands), `docs/adr/` entry for localhost session bootstrap and OpenAPI ownership
- **Delete if not durable:** none from this plan; keep the approved spec, promote operating instructions after verification passes

---

## File Map

| Path | Role |
|------|------|
| `mise.toml` | Pins Erlang, Elixir, Node, pnpm, and just for reproducible dev shells |
| `justfile` | Cross-language format, lint, typecheck, test, and build entrypoints |
| `pnpm-workspace.yaml` | Declares `apps/web` as the sole JS workspace package |
| `package.json` | Root pnpm scripts that delegate to `just` |
| `.gitignore` | Ignores build artifacts, `_build`, `deps`, `node_modules`, runtime data, generated OpenAPI/types |
| `config/policies/default.yaml` | Safe baseline policy file extended by Plan 2 |
| `apps/core/mix.exs` | Elixir app definition, release config, asset-copy alias |
| `apps/core/config/config.exs` | App config including `Maestro.RuntimePaths` data directory |
| `apps/core/config/dev.exs` | Loopback endpoint, SQLite path, session secret |
| `apps/core/config/test.exs` | Isolated test SQLite database under `MIX_TEST_TMP` |
| `apps/core/lib/maestro/runtime_paths.ex` | Platform data-directory resolver |
| `apps/core/lib/maestro/installation.ex` | Bootstrap token lifecycle and session secret persistence |
| `apps/core/lib/maestro_web/api_spec.ex` | OpenAPI root document |
| `apps/core/lib/maestro_web/schemas/*.ex` | Shared OpenAPI schemas |
| `apps/core/lib/maestro_web/controllers/health_controller.ex` | `GET /api/v1/health` |
| `apps/core/lib/maestro_web/controllers/session_controller.ex` | `POST /api/v1/session/bootstrap` |
| `apps/core/lib/maestro_web/controllers/page_controller.ex` | Serves compiled React `index.html` |
| `apps/core/lib/maestro_web/plugs/loopback_only.ex` | Rejects non-loopback hosts unless dev override enabled |
| `apps/core/lib/maestro_web/plugs/require_session.ex` | Rejects unauthenticated API access |
| `apps/core/lib/maestro_web/endpoint.ex` | Session, CSRF, and static plugs |
| `apps/core/lib/maestro_web/router.ex` | API and SPA route boundaries |
| `apps/core/priv/repo/migrations/*_create_installation_settings.exs` | SQLite table for session secret and bootstrap tokens |
| `apps/core/priv/static/` | React production build output and exported `openapi.json` |
| `apps/core/test/maestro/runtime_paths_test.exs` | RuntimePaths unit tests |
| `apps/core/test/maestro/installation_test.exs` | Bootstrap token tests |
| `apps/core/test/maestro_web/controllers/health_controller_test.exs` | Health endpoint tests |
| `apps/core/test/maestro_web/controllers/session_controller_test.exs` | Bootstrap and CSRF boundary tests |
| `apps/web/package.json` | Vite, Vitest, Testing Library, openapi-typescript scripts |
| `apps/web/tsconfig.json` | Strict compiler options, no `any`, no unchecked indexed access |
| `apps/web/tsconfig.app.json` | App compilation scope |
| `apps/web/tsconfig.node.json` | Vite config compilation scope |
| `apps/web/vite.config.ts` | Dev server proxy to Phoenix, production `outDir` to Phoenix static |
| `apps/web/vitest.config.ts` | Vitest + jsdom setup |
| `apps/web/src/main.tsx` | React entry |
| `apps/web/src/App.tsx` | Shell UI calling generated health client |
| `apps/web/src/api/client.ts` | Cookie-aware fetch wrapper with CSRF header injection |
| `apps/web/src/api/generated.ts` | Generated from exported OpenAPI (committed after generation) |
| `apps/web/src/api/health.ts` | Typed health fetch helper |
| `apps/web/src/App.test.tsx` | Shell component test |
| `apps/web/src/test/setup.ts` | Testing Library setup |

---

### Task 1: Root toolchain and polyglot workspace scaffold

**Files:**
- Create: `mise.toml`
- Create: `justfile`
- Create: `pnpm-workspace.yaml`
- Create: `package.json`
- Modify: `.gitignore`
- Create: `config/policies/default.yaml`
- Create: `README.md`

- [ ] **Step 1: Pin development tools with mise**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
mise use -E erlang@latest elixir@latest node@lts pnpm@latest just@latest
mise install
```

Expected: `mise.toml` is created or updated with tool entries; `mise doctor` reports all tools installed.

- [ ] **Step 2: Write root workspace files**

Create `mise.toml`:

```toml
[tools]
erlang = "latest"
elixir = "latest"
node = "lts"
pnpm = "latest"
just = "latest"

[env]
MAESTRO_ENV = "dev"
```

Create `pnpm-workspace.yaml`:

```yaml
packages:
  - "apps/web"
```

Create root `package.json`:

```json
{
  "name": "maestro",
  "private": true,
  "scripts": {
    "format-check": "just format-check",
    "lint": "just lint",
    "typecheck": "just typecheck",
    "test": "just test",
    "build": "just build"
  }
}
```

Create `config/policies/default.yaml`:

```yaml
version: 1
name: default
description: Built-in safe defaults loaded before repository-specific policy layers.
```

Replace `.gitignore` with:

```gitignore
.DS_Store
.superpowers/

# Elixir
/apps/core/_build/
/apps/core/deps/
/apps/core/*.ez
/apps/core/erl_crash.dump
/apps/core/priv/static/assets/
/apps/core/priv/static/openapi.json
/apps/core/priv/static/index.html
/apps/core/priv/static/vite.svg

# React
/apps/web/node_modules/
/apps/web/dist/
/apps/web/coverage/

# Runtime data (never commit local databases)
/var/
/tmp/maestro-test/

# Editor
.idea/
.vscode/
```

Create `README.md`:

```markdown
# Maestro

Local AI-orchestrated engineering review control plane.

## Development prerequisites

Install [mise](https://mise.jdx.dev/), then from the repository root:

```bash
mise install
just setup
```

## Common commands

```bash
just format-check
just lint
just typecheck
just test
just build
```

## Local bootstrap

On first start, Maestro prints a loopback URL containing a short-lived bootstrap token. Opening that URL exchanges the token for an HttpOnly session cookie and redirects to the React shell.
```

- [ ] **Step 3: Write the root justfile skeleton**

Create `justfile`:

```make
set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

setup:
    mise install
    mix local.hex --force
    mix local.rebar --force
    mix archive.install hex phx_new --force
    pnpm install --dir apps/web

format-check:
    mix format --check-formatted --dot-formatter apps/core/.formatter.exs
    pnpm --dir apps/web run format:check

lint:
    pnpm --dir apps/web run lint

typecheck:
    pnpm --dir apps/web run typecheck

test:
    mix test --cwd apps/core
    pnpm --dir apps/web run test

build:
    pnpm --dir apps/web run build
    mix assets.deploy --cwd apps/core
    mix compile --cwd apps/core

dev:
    pnpm --dir apps/web exec concurrently "mix phx.server --cwd apps/core" "pnpm --dir apps/web run dev"
```

- [ ] **Step 4: Verify mise and workspace files exist**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
test -f mise.toml
test -f justfile
test -f pnpm-workspace.yaml
test -f package.json
test -f config/policies/default.yaml
```

Expected: all commands exit `0`.

- [ ] **Step 5: Commit**

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
git add mise.toml justfile pnpm-workspace.yaml package.json .gitignore config/policies/default.yaml README.md
git commit -m "$(cat <<'EOF'
build: scaffold root toolchain and polyglot workspace

Establish mise, just, and pnpm workspace boundaries so later plans can add
Elixir and React applications with shared verification commands.
EOF
)"
```

---

### Task 2: Generate Phoenix API application with Ecto SQLite

**Files:**
- Create: `apps/core/**` (Phoenix generator output, then customized)
- Modify: `apps/core/mix.exs`
- Modify: `apps/core/config/config.exs`
- Modify: `apps/core/config/dev.exs`
- Modify: `apps/core/config/test.exs`
- Modify: `apps/core/config/runtime.exs`
- Create: `apps/core/.formatter.exs`
- Create: `apps/core/test/maestro/repo_test.exs`

- [ ] **Step 1: Generate the API-only Phoenix app**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
mix phx.new apps/core \
  --app maestro \
  --module Maestro \
  --database sqlite3 \
  --no-html \
  --no-assets \
  --binary-id
```

Expected: generator creates `apps/core` with `MaestroWeb.Endpoint`, `Maestro.Repo`, and an ExUnit test harness.

- [ ] **Step 2: Install generated dependencies and OpenApiSpex**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix deps.get
mix igniter.install open_api_spex
```

Expected: the SQLite dependency generated by Phoenix and the latest compatible
OpenApiSpex dependency resolve without a manually selected version.

- [ ] **Step 3: Configure SQLite repo paths**

Replace `apps/core/config/config.exs` repo block with:

```elixir
import Config

config :maestro, Maestro.Repo,
  database: {:system, "MAESTRO_DATABASE_PATH", "priv/maestro_dev.db"},
  pool_size: 5,
  journal_mode: :wal,
  foreign_keys: :on,
  busy_timeout: 5_000,
  show_sensitive_data_on_connection_error: true

config :maestro, MaestroWeb.Endpoint,
  url: [host: "127.0.0.1"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [json: MaestroWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Maestro.PubSub,
  live_view: [signing_salt: "maestro_dev_salt"]

config :maestro, :runtime_paths,
  data_dir_env: "MAESTRO_DATA_DIR"

config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

config :phoenix, :json_library, Jason

import_config "#{config_env()}.exs"
```

Replace `apps/core/config/dev.exs` with:

```elixir
import Config

config :maestro, MaestroWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4000],
  check_origin: ["//127.0.0.1:4000", "//localhost:4000"],
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "dev_only_secret_key_base_replace_in_runtime",
  watchers: []

config :maestro, dev_routes: true
config :maestro, :allow_non_loopback, false
config :logger, level: :info
```

Replace `apps/core/config/test.exs` with:

```elixir
import Config

config :maestro, Maestro.Repo,
  database: Path.join(System.tmp_dir!(), "maestro_test_#{System.system_time(:second)}.db"),
  pool: Ecto.Adapters.SQL.Sandbox,
  journal_mode: :wal,
  foreign_keys: :on,
  busy_timeout: 5_000

config :maestro, MaestroWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "test_secret_key_base_must_be_at_least_64_bytes_long_for_plug",
  server: false

config :maestro, :allow_non_loopback, true
config :logger, level: :warning
```

Replace `apps/core/config/runtime.exs` database section with:

```elixir
import Config

if config_env() == :prod do
  database_path =
    System.get_env("MAESTRO_DATABASE_PATH") ||
      raise "MAESTRO_DATABASE_PATH is missing"

  config :maestro, Maestro.Repo,
    database: database_path,
    journal_mode: :wal,
    foreign_keys: :on,
    busy_timeout: 5_000
end
```

Edit `apps/core/lib/maestro/repo.ex` to use the SQLite adapter:

```elixir
defmodule Maestro.Repo do
  use Ecto.Repo,
    otp_app: :maestro,
    adapter: Ecto.Adapters.SQLite3
end
```

- [ ] **Step 4: Test required SQLite pragmas**

Create `apps/core/test/maestro/repo_test.exs`:

```elixir
defmodule Maestro.RepoTest do
  use Maestro.DataCase, async: false

  test "enables foreign keys and write-ahead logging" do
    assert %{rows: [[1]]} = Ecto.Adapters.SQL.query!(Maestro.Repo, "PRAGMA foreign_keys")
    assert %{rows: [[mode]]} = Ecto.Adapters.SQL.query!(Maestro.Repo, "PRAGMA journal_mode")
    assert String.downcase(mode) == "wal"
  end
end
```

- [ ] **Step 5: Verify compilation and SQLite configuration**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix ecto.create
mix test test/maestro/repo_test.exs
```

Expected: database file is created and both required SQLite pragmas are active.

- [ ] **Step 6: Commit**

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
git add apps/core
git commit -m "$(cat <<'EOF'
feat: add Phoenix JSON application backed by Ecto SQLite

Generate the core OTP app with binary IDs and SQLite persistence so later
domain plans can migrate against a local embedded database.
EOF
)"
```

---

### Task 3: RuntimePaths data-directory resolver (TDD)

**Files:**
- Create: `apps/core/lib/maestro/runtime_paths.ex`
- Create: `apps/core/test/maestro/runtime_paths_test.exs`
- Modify: `apps/core/lib/maestro/application.ex`

- [ ] **Step 1: Write the failing test**

Create `apps/core/test/maestro/runtime_paths_test.exs`:

```elixir
defmodule Maestro.RuntimePathsTest do
  use ExUnit.Case, async: true

  alias Maestro.RuntimePaths

  test "uses MAESTRO_DATA_DIR when set" do
    custom_dir = Path.join(System.tmp_dir!(), "maestro-custom-data")

    assert RuntimePaths.data_dir(%{"MAESTRO_DATA_DIR" => custom_dir}) == custom_dir
  end

  test "defaults to platform-specific user data directory" do
    data_dir = RuntimePaths.data_dir(%{})

    assert is_binary(data_dir)
    assert String.contains?(data_dir, "Maestro")
  end

  test "database_path joins maestro.db under the data directory" do
    custom_dir = Path.join(System.tmp_dir!(), "maestro-db-path")

    assert RuntimePaths.database_path(%{"MAESTRO_DATA_DIR" => custom_dir}) ==
             Path.join(custom_dir, "maestro.db")
  end

  test "artifacts_dir supports an isolated test override" do
    custom_dir = Path.join(System.tmp_dir!(), "maestro-artifacts")

    assert RuntimePaths.artifacts_dir(%{"MAESTRO_ARTIFACTS_DIR" => custom_dir}) ==
             custom_dir
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix test test/maestro/runtime_paths_test.exs
```

Expected: FAIL with `module Maestro.RuntimePaths is not available`.

- [ ] **Step 3: Write minimal implementation**

Create `apps/core/lib/maestro/runtime_paths.ex`:

```elixir
defmodule Maestro.RuntimePaths do
  @moduledoc """
  Resolves Maestro's per-user data directory and derived storage paths.
  """

  @app_name "Maestro"

  @spec data_dir(map()) :: String.t()
  def data_dir(env \\ System.get_env()) do
    case Map.get(env, "MAESTRO_DATA_DIR") do
      dir when is_binary(dir) and dir != "" ->
        dir

      _ ->
        default_data_dir()
    end
  end

  @spec database_path(map()) :: String.t()
  def database_path(env \\ System.get_env()) do
    Path.join(data_dir(env), "maestro.db")
  end

  @spec artifacts_dir(map()) :: String.t()
  def artifacts_dir(env \\ System.get_env()) do
    case Map.get(env, "MAESTRO_ARTIFACTS_DIR") do
      dir when is_binary(dir) and dir != "" -> dir
      _ -> Path.join(data_dir(env), "artifacts")
    end
  end

  @spec ensure_data_dir!(map()) :: :ok
  def ensure_data_dir!(env \\ System.get_env()) do
    File.mkdir_p!(data_dir(env))
    File.mkdir_p!(artifacts_dir(env))
    :ok
  end

  defp default_data_dir do
    case :os.type() do
      {:unix, :darwin} ->
        Path.join([
          System.get_env("HOME") || raise "HOME is not set",
          "Library",
          "Application Support",
          @app_name
        ])

      {:unix, _} ->
        base =
          System.get_env("XDG_DATA_HOME") ||
            Path.join([
              System.get_env("HOME") || raise "HOME is not set",
              ".local",
              "share"
            ])

        Path.join(base, "maestro")

      _ ->
        raise "unsupported operating system"
    end
  end
end
```

Update `apps/core/lib/maestro/application.ex` `start/2` to call `Maestro.RuntimePaths.ensure_data_dir!()` before `Maestro.Repo` starts and export `MAESTRO_DATABASE_PATH` when unset:

```elixir
defmodule Maestro.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    :ok = Maestro.RuntimePaths.ensure_data_dir!()

    unless System.get_env("MAESTRO_DATABASE_PATH") do
      System.put_env("MAESTRO_DATABASE_PATH", Maestro.RuntimePaths.database_path())
    end

    children = [
      MaestroWeb.Telemetry,
      Maestro.Repo,
      {DNSCluster, query: Application.get_env(:maestro, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Maestro.PubSub},
      MaestroWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: Maestro.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix test test/maestro/runtime_paths_test.exs
```

Expected: `3 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
git add apps/core/lib/maestro/runtime_paths.ex apps/core/lib/maestro/application.ex apps/core/test/maestro/runtime_paths_test.exs
git commit -m "$(cat <<'EOF'
feat: resolve platform runtime data and database paths

Centralize per-user storage location selection so SQLite and future artifact
stores use the same data directory across macOS and Linux.
EOF
)"
```

---

### Task 4: React strict-TypeScript Vite shell with Vitest (TDD)

**Files:**
- Create: `apps/web/**`
- Create: `apps/web/src/App.test.tsx`
- Create: `apps/web/src/test/setup.ts`

- [ ] **Step 1: Generate the React TypeScript app**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
pnpm create vite apps/web --template react-ts
cd apps/web
pnpm install
pnpm add -D vitest @vitest/coverage-v8 jsdom @testing-library/react @testing-library/jest-dom @testing-library/user-event eslint @eslint/js typescript-eslint eslint-plugin-react-hooks eslint-plugin-react-refresh prettier concurrently
```

Expected: `apps/web` contains Vite React TypeScript scaffold and lockfile entries under the workspace.

- [ ] **Step 2: Write the failing shell test**

Create `apps/web/src/test/setup.ts`:

```typescript
import "@testing-library/jest-dom/vitest";
```

Create `apps/web/src/App.test.tsx`:

```typescript
import { render, screen } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import App from "./App";

describe("App", () => {
  it("renders the Maestro shell heading", () => {
    render(<App />);

    expect(
      screen.getByRole("heading", { name: "Maestro" }),
    ).toBeInTheDocument();
  });
});
```

- [ ] **Step 3: Run test to verify it fails**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/web
pnpm run test
```

Expected: FAIL because `test` script is not configured yet or heading text does not match.

- [ ] **Step 4: Configure strict TypeScript, Vitest, ESLint, and shell component**

Replace `apps/web/tsconfig.json`:

```json
{
  "files": [],
  "references": [
    { "path": "./tsconfig.app.json" },
    { "path": "./tsconfig.node.json" }
  ]
}
```

Replace `apps/web/tsconfig.app.json`:

```json
{
  "compilerOptions": {
    "tsBuildInfoFile": "./node_modules/.tmp/tsconfig.app.tsbuildinfo",
    "target": "ES2022",
    "useDefineForClassFields": true,
    "lib": ["ES2022", "DOM", "DOM.Iterable"],
    "module": "ESNext",
    "skipLibCheck": true,
    "moduleResolution": "bundler",
    "allowImportingTsExtensions": true,
    "verbatimModuleSyntax": true,
    "moduleDetection": "force",
    "noEmit": true,
    "jsx": "react-jsx",
    "strict": true,
    "noUnusedLocals": true,
    "noUnusedParameters": true,
    "noFallthroughCasesInSwitch": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "erasableSyntaxOnly": true,
    "noUncheckedSideEffectImports": true
  },
  "include": ["src"]
}
```

Replace `apps/web/tsconfig.node.json`:

```json
{
  "compilerOptions": {
    "tsBuildInfoFile": "./node_modules/.tmp/tsconfig.node.tsbuildinfo",
    "target": "ES2023",
    "lib": ["ES2023"],
    "module": "ESNext",
    "skipLibCheck": true,
    "moduleResolution": "bundler",
    "allowImportingTsExtensions": true,
    "verbatimModuleSyntax": true,
    "moduleDetection": "force",
    "noEmit": true,
    "strict": true,
    "noUnusedLocals": true,
    "noUnusedParameters": true,
    "noFallthroughCasesInSwitch": true
  },
  "include": ["vite.config.ts", "vitest.config.ts"]
}
```

Create `apps/web/vitest.config.ts`:

```typescript
import { defineConfig } from "vitest/config";
import react from "@vitejs/plugin-react";

export default defineConfig({
  plugins: [react()],
  test: {
    environment: "jsdom",
    setupFiles: ["./src/test/setup.ts"],
    css: true,
  },
});
```

Replace `apps/web/vite.config.ts`:

```typescript
import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";

export default defineConfig({
  plugins: [react()],
  server: {
    proxy: {
      "/api": "http://127.0.0.1:4000",
    },
  },
  build: {
    outDir: "../core/priv/static",
    emptyOutDir: false,
  },
});
```

Replace `apps/web/src/App.tsx`:

```tsx
function App() {
  return (
    <main>
      <h1>Maestro</h1>
      <p>Local engineering review control plane</p>
    </main>
  );
}

export default App;
```

Replace `apps/web/src/main.tsx`:

```tsx
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";

import App from "./App";
import "./index.css";

const rootElement = document.getElementById("root");

if (rootElement === null) {
  throw new Error("Root element #root was not found");
}

createRoot(rootElement).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
```

Update `apps/web/package.json` scripts section:

```json
{
  "scripts": {
    "dev": "vite",
    "build": "tsc -b && vite build",
    "preview": "vite preview",
    "test": "vitest run",
    "typecheck": "tsc -b --pretty false",
    "lint": "eslint .",
    "format:check": "prettier --check \"src/**/*.{ts,tsx,css}\" \"*.{ts,json}\""
  }
}
```

Create `apps/web/eslint.config.js`:

```javascript
import js from "@eslint/js";
import reactHooks from "eslint-plugin-react-hooks";
import reactRefresh from "eslint-plugin-react-refresh";
import tseslint from "typescript-eslint";

export default tseslint.config(
  { ignores: ["dist", "src/api/generated.ts"] },
  {
    extends: [js.configs.recommended, ...tseslint.configs.strictTypeChecked],
    files: ["**/*.{ts,tsx}"],
    languageOptions: {
      parserOptions: {
        projectService: true,
        tsconfigRootDir: import.meta.dirname,
      },
    },
    plugins: {
      "react-hooks": reactHooks,
      "react-refresh": reactRefresh,
    },
    rules: {
      ...reactHooks.configs.recommended.rules,
      "react-refresh/only-export-components": [
        "warn",
        { allowConstantExport: true },
      ],
      "@typescript-eslint/no-explicit-any": "error",
      "@typescript-eslint/consistent-type-assertions": [
        "error",
        { assertionStyle: "never" },
      ],
      "@typescript-eslint/no-unsafe-assignment": "error",
      "@typescript-eslint/no-unsafe-member-access": "error",
      "@typescript-eslint/no-unsafe-call": "error",
      "@typescript-eslint/no-unsafe-return": "error",
      "@typescript-eslint/no-unsafe-argument": "error",
    },
  },
);
```

- [ ] **Step 5: Run test to verify it passes**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/web
pnpm run test
pnpm run typecheck
pnpm run lint
```

Expected: tests pass; typecheck and lint exit `0`.

- [ ] **Step 6: Commit**

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
git add apps/web
git commit -m "$(cat <<'EOF'
feat: add strict-TypeScript React shell with Vitest coverage

Introduce the Vite frontend workspace with strict compiler and ESLint rules
so later UI plans can rely on generated API types without unsafe assertions.
EOF
)"
```

---

### Task 5: Health endpoint and OpenAPI schema (TDD)

**Files:**
- Create: `apps/core/lib/maestro_web/api_spec.ex`
- Create: `apps/core/lib/maestro_web/schemas/health_response.ex`
- Create: `apps/core/lib/maestro_web/controllers/health_controller.ex`
- Create: `apps/core/lib/maestro_web/controllers/fallback_controller.ex`
- Modify: `apps/core/lib/maestro_web/router.ex`
- Create: `apps/core/test/maestro_web/controllers/health_controller_test.exs`
- Create: `apps/core/test/maestro_web/openapi_test.exs`

- [ ] **Step 1: Write the failing health controller test**

Create `apps/core/test/maestro_web/controllers/health_controller_test.exs`:

```elixir
defmodule MaestroWeb.HealthControllerTest do
  use MaestroWeb.ConnCase, async: true

  test "GET /api/v1/health returns ok status on loopback", %{conn: conn} do
    conn =
      conn
      |> put_req_header("host", "127.0.0.1")
      |> get(~p"/api/v1/health")

    assert %{
             "status" => "ok",
             "service" => "maestro",
             "version" => version
           } = json_response(conn, 200)

    assert is_binary(version)
  end
end
```

Create `apps/core/test/maestro_web/openapi_test.exs`:

```elixir
defmodule MaestroWeb.OpenApiTest do
  use ExUnit.Case, async: true

  test "every documented operation has a unique operation id" do
    spec = MaestroWeb.ApiSpec.spec()

    operation_ids =
      spec.paths
      |> Map.values()
      |> Enum.flat_map(fn path_item ->
        path_item
        |> Map.take([:get, :post, :put, :patch, :delete])
        |> Map.values()
        |> Enum.map(& &1.operationId)
      end)

    assert Enum.all?(operation_ids, &is_binary/1)
    assert Enum.uniq(operation_ids) == operation_ids
  end
end
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix test test/maestro_web/controllers/health_controller_test.exs
```

Expected: FAIL with route not found or undefined controller.

- [ ] **Step 3: Implement OpenAPI schemas, controller, and route**

Create `apps/core/lib/maestro_web/schemas/health_response.ex`:

```elixir
defmodule MaestroWeb.Schemas.HealthResponse do
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "HealthResponse",
    type: :object,
    required: [:status, :service, :version],
    properties: %{
      status: %OpenApiSpex.Schema{type: :string, enum: ["ok"]},
      service: %OpenApiSpex.Schema{type: :string, enum: ["maestro"]},
      version: %OpenApiSpex.Schema{type: :string}
    }
  })
end
```

Create `apps/core/lib/maestro_web/api_spec.ex`:

```elixir
defmodule MaestroWeb.ApiSpec do
  alias MaestroWeb.Schemas.HealthResponse
  alias OpenApiSpex.{Components, Info, OpenApi, Paths, Server}
  @behaviour OpenApiSpex.OpenApi

  @impl OpenApi
  def spec do
    %OpenApi{
      info: %Info{
        title: "Maestro API",
        version: to_string(Application.spec(:maestro, :vsn))
      },
      servers: [%Server{url: "http://127.0.0.1:4000", description: "Local loopback"}],
      paths: %{
        "/api/v1/health" => %{
          get: %OpenApiSpex.Operation{
            tags: ["System"],
            summary: "Health check",
            operationId: "getHealth",
            responses: %{
              200 => {"Health response", "application/json", HealthResponse}
            }
          }
        }
      },
      components: %Components{schemas: %{}}
    }
  end
end
```

Create `apps/core/lib/maestro_web/controllers/health_controller.ex`:

```elixir
defmodule MaestroWeb.HealthController do
  use MaestroWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias MaestroWeb.Schemas.HealthResponse

  tags ["System"]

  operation :show,
    summary: "Health check",
    responses: %{200 => {"Health response", "application/json", HealthResponse}}

  def show(conn, _params) do
    json(conn, %{
      status: "ok",
      service: "maestro",
      version: to_string(Application.spec(:maestro, :vsn))
    })
  end
end
```

Create `apps/core/lib/maestro_web/controllers/fallback_controller.ex`:

```elixir
defmodule MaestroWeb.FallbackController do
  use MaestroWeb, :controller

  def call(conn, {:error, :unauthorized}) do
    conn
    |> put_status(:unauthorized)
    |> json(%{error: "unauthorized"})
  end

  def call(conn, {:error, :forbidden}) do
    conn
    |> put_status(:forbidden)
    |> json(%{error: "forbidden"})
  end

  def call(conn, {:error, :invalid_token}) do
    conn
    |> put_status(:unauthorized)
    |> json(%{error: "invalid_bootstrap_token"})
  end
end
```

Replace `apps/core/lib/maestro_web/router.ex` with:

```elixir
defmodule MaestroWeb.Router do
  use MaestroWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
    plug OpenApiSpex.Plug.PutApiSpec, module: MaestroWeb.ApiSpec
  end

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_flash
    plug :protect_from_forgery
  end

  scope "/api/v1", MaestroWeb do
    pipe_through :api

    get "/health", HealthController, :show
    get "/openapi", OpenApiSpex.Plug.RenderSpec, []
  end

  scope "/", MaestroWeb do
    pipe_through :browser

    get "/*path", PageController, :index
  end
end
```

Add a temporary `apps/core/lib/maestro_web/controllers/page_controller.ex` so compilation succeeds before Task 10:

```elixir
defmodule MaestroWeb.PageController do
  use MaestroWeb, :controller

  def index(conn, _params) do
    text(conn, "Maestro shell assets not built yet")
  end
end
```

Register OpenAPI in `apps/core/lib/maestro_web/endpoint.ex` by adding before the router plug:

```elixir
  plug OpenApiSpex.Plug.PutApiSpec, module: MaestroWeb.ApiSpec
```

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix test test/maestro_web/controllers/health_controller_test.exs
```

Expected: `1 test, 0 failures`.

- [ ] **Step 5: Commit**

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
git add apps/core/lib/maestro_web apps/core/test/maestro_web/controllers/health_controller_test.exs
git commit -m "$(cat <<'EOF'
feat: expose loopback health endpoint with OpenAPI schema

Add the first versioned JSON route and OpenApiSpex document so the frontend
can generate strict TypeScript clients from the exported specification.
EOF
)"
```

---

### Task 6: Installation settings, bootstrap token exchange, and session cookie (TDD)

**Files:**
- Create: `apps/core/lib/maestro/installation.ex`
- Create: `apps/core/lib/maestro/installation/setting.ex`
- Create: `apps/core/priv/repo/migrations/*_create_installation_settings.exs`
- Create: `apps/core/lib/maestro_web/controllers/session_controller.ex`
- Create: `apps/core/lib/maestro_web/schemas/bootstrap_request.ex`
- Create: `apps/core/lib/maestro_web/schemas/bootstrap_response.ex`
- Modify: `apps/core/lib/maestro_web/api_spec.ex`
- Modify: `apps/core/lib/maestro_web/router.ex`
- Create: `apps/core/test/maestro/installation_test.exs`
- Create: `apps/core/test/maestro_web/controllers/session_controller_test.exs`
- Modify: `apps/core/test/support/conn_case.ex`

- [ ] **Step 1: Write failing installation and session tests**

Create `apps/core/test/maestro/installation_test.exs`:

```elixir
defmodule Maestro.InstallationTest do
  use Maestro.DataCase, async: true

  alias Maestro.Installation

  test "issue_bootstrap_token/0 returns a one-time token" do
    assert {:ok, token} = Installation.issue_bootstrap_token()
    assert byte_size(token) >= 32
  end

  test "ensure_ready!/0 creates the singleton installation setting" do
    assert :ok = Installation.ensure_ready!()
    assert {:ok, session_secret} = Installation.session_secret()
    assert is_binary(session_secret)
  end

  test "exchange_bootstrap_token/1 succeeds once then rejects reuse" do
    {:ok, token} = Installation.issue_bootstrap_token()

    assert {:ok, session_secret} = Installation.exchange_bootstrap_token(token)
    assert is_binary(session_secret)
    assert {:error, :invalid_token} = Installation.exchange_bootstrap_token(token)
  end
end
```

Create `apps/core/test/maestro_web/controllers/session_controller_test.exs`:

```elixir
defmodule MaestroWeb.SessionControllerTest do
  use MaestroWeb.ConnCase, async: true

  alias Maestro.Installation

  test "POST /api/v1/session/bootstrap sets session cookie and returns csrf token", %{conn: conn} do
    {:ok, token} = Installation.issue_bootstrap_token()

    conn =
      conn
      |> put_req_header("host", "127.0.0.1")
      |> post(~p"/api/v1/session/bootstrap", %{"token" => token})

    assert %{"status" => "authenticated", "csrf_token" => csrf_token} = json_response(conn, 200)
    assert is_binary(csrf_token)
    assert get_resp_cookie(conn, "_maestro_key") != nil
  end

  test "POST /api/v1/session/bootstrap rejects invalid token", %{conn: conn} do
    conn =
      conn
      |> put_req_header("host", "127.0.0.1")
      |> post(~p"/api/v1/session/bootstrap", %{"token" => "not-valid"})

    assert json_response(conn, 401)["error"] == "invalid_bootstrap_token"
  end
end
```

Create `apps/core/test/support/data_case.ex` if the generator did not add it:

```elixir
defmodule Maestro.DataCase do
  use ExUnit.CaseTemplate

  using do
    quote do
      alias Maestro.Repo
      import Ecto
      import Ecto.Changeset
      import Ecto.Query
      import Maestro.DataCase
    end
  end

  setup tags do
    Maestro.DataCase.setup_sandbox(tags)
    :ok
  end

  def setup_sandbox(tags) do
    pid = Ecto.Adapters.SQL.Sandbox.start_owner!(Maestro.Repo, shared: not tags[:async])
    on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)
  end

  def errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, options} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        options |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
```

Add this helper to `MaestroWeb.ConnCase` and import
`MaestroWeb.ConnCase` from its `using` quote:

```elixir
def authenticated_conn(conn) do
  conn
  |> Plug.Test.init_test_session(%{authenticated: true})
  |> Plug.Conn.put_req_header("x-csrf-token", Plug.CSRFProtection.get_csrf_token())
end
```

Ensure `apps/core/test/test_helper.exs` contains:

```elixir
ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(Maestro.Repo, :manual)
```

- [ ] **Step 2: Run tests to verify they fail**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix test test/maestro/installation_test.exs test/maestro_web/controllers/session_controller_test.exs
```

Expected: FAIL because migration, schema, and controller modules are missing.

- [ ] **Step 3: Create migration and installation domain**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix ecto.gen.migration create_installation_settings
```

Replace the generated migration with:

```elixir
defmodule Maestro.Repo.Migrations.CreateInstallationSettings do
  use Ecto.Migration

  def change do
    create table(:installation_settings, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :session_secret, :string, null: false
      add :bootstrap_token_hash, :string
      add :bootstrap_token_expires_at, :utc_datetime_usec
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:installation_settings, [:bootstrap_token_hash],
             where: "bootstrap_token_hash IS NOT NULL"
           )
  end
end
```

Create `apps/core/lib/maestro/installation/setting.ex`:

```elixir
defmodule Maestro.Installation.Setting do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  schema "installation_settings" do
    field :session_secret, :string
    field :bootstrap_token_hash, :string
    field :bootstrap_token_expires_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(setting, attrs) do
    setting
    |> cast(attrs, [:session_secret, :bootstrap_token_hash, :bootstrap_token_expires_at])
    |> validate_required([:session_secret])
  end
end
```

Create `apps/core/lib/maestro/installation.ex`:

```elixir
defmodule Maestro.Installation do
  import Ecto.Query, warn: false

  alias Maestro.Installation.Setting
  alias Maestro.Repo

  @bootstrap_ttl_seconds 300

  @spec ensure_ready!() :: :ok
  def ensure_ready! do
    case fetch_or_create_setting() do
      {:ok, _setting} -> :ok
      {:error, changeset} -> raise "installation initialization failed: #{inspect(changeset.errors)}"
    end
  end

  @spec issue_bootstrap_token() :: {:ok, String.t()} | {:error, Ecto.Changeset.t()}
  def issue_bootstrap_token do
    token = Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)
    token_hash = hash_token(token)
    expires_at = DateTime.add(DateTime.utc_now(), @bootstrap_ttl_seconds, :second)

    with {:ok, setting} <- fetch_or_create_setting(),
         {:ok, _setting} <-
           setting
           |> Setting.changeset(%{
             bootstrap_token_hash: token_hash,
             bootstrap_token_expires_at: expires_at
           })
           |> Repo.update() do
      {:ok, token}
    end
  end

  @spec exchange_bootstrap_token(String.t()) :: {:ok, String.t()} | {:error, :invalid_token}
  def exchange_bootstrap_token(token) when is_binary(token) do
    token_hash = hash_token(token)
    now = DateTime.utc_now()

    case Repo.one(
           from s in Setting,
             where: s.bootstrap_token_hash == ^token_hash,
             where: s.bootstrap_token_expires_at > ^now
         ) do
      %Setting{} = setting ->
        Repo.transaction(fn ->
          case Repo.update(
                 Setting.changeset(setting, %{
                   bootstrap_token_hash: nil,
                   bootstrap_token_expires_at: nil
                 })
               ) do
            {:ok, _setting} -> setting.session_secret
            {:error, changeset} -> Repo.rollback(changeset)
          end
        end)
        |> case do
          {:ok, session_secret} -> {:ok, session_secret}
          {:error, _changeset} -> {:error, :invalid_token}
        end

      _ ->
        {:error, :invalid_token}
    end
  end

  @spec session_secret() :: {:ok, String.t()} | {:error, Ecto.Changeset.t()}
  def session_secret do
    with {:ok, setting} <- fetch_or_create_setting() do
      {:ok, setting.session_secret}
    end
  end

  defp fetch_or_create_setting do
    case Repo.one(Setting) do
      %Setting{} = setting ->
        {:ok, setting}

      nil ->
        %Setting{}
        |> Setting.changeset(%{
          session_secret: Base.url_encode64(:crypto.strong_rand_bytes(48), padding: false)
        })
        |> Repo.insert()
    end
  end

  defp hash_token(token) do
    :crypto.hash(:sha256, token) |> Base.encode16(case: :lower)
  end
end
```

Create `apps/core/lib/maestro_web/schemas/bootstrap_request.ex`:

```elixir
defmodule MaestroWeb.Schemas.BootstrapRequest do
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "BootstrapRequest",
    type: :object,
    required: [:token],
    properties: %{
      token: %OpenApiSpex.Schema{type: :string, minLength: 16}
    }
  })
end
```

Create `apps/core/lib/maestro_web/schemas/bootstrap_response.ex`:

```elixir
defmodule MaestroWeb.Schemas.BootstrapResponse do
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "BootstrapResponse",
    type: :object,
    required: [:status, :csrf_token],
    properties: %{
      status: %OpenApiSpex.Schema{type: :string, enum: ["authenticated"]},
      csrf_token: %OpenApiSpex.Schema{type: :string}
    }
  })
end
```

Create `apps/core/lib/maestro_web/controllers/session_controller.ex`:

```elixir
defmodule MaestroWeb.SessionController do
  use MaestroWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Maestro.Installation
  alias MaestroWeb.Schemas.{BootstrapRequest, BootstrapResponse}

  action_fallback MaestroWeb.FallbackController

  tags ["Session"]

  operation :bootstrap,
    summary: "Exchange bootstrap token for a local session",
    request_body: {"Bootstrap token", "application/json", BootstrapRequest},
    responses: %{
      200 => {"Authenticated", "application/json", BootstrapResponse},
      401 => {"Invalid token", "application/json", OpenApiSpex.JsonErrorResponse}
    }

  def bootstrap(conn, %{"token" => token}) do
    case Installation.exchange_bootstrap_token(token) do
      {:ok, _session_secret} ->
        conn
        |> configure_session(renew: true)
        |> put_session(:authenticated, true)
        |> put_session(:issued_at, DateTime.to_iso8601(DateTime.utc_now()))
        |> json(%{
          status: "authenticated",
          csrf_token: Plug.CSRFProtection.get_csrf_token()
        })

      {:error, :invalid_token} ->
        {:error, :invalid_token}
    end
  end
end
```

Update `apps/core/lib/maestro_web/api_spec.ex` `paths` to add:

```elixir
        "/api/v1/session/bootstrap" => %{
          post: %OpenApiSpex.Operation{
            tags: ["Session"],
            summary: "Exchange bootstrap token for a local session",
            operationId: "postSessionBootstrap",
            requestBody:
              OpenApiSpex.RequestBody.request_body(
                "Bootstrap token",
                "application/json",
                MaestroWeb.Schemas.BootstrapRequest,
                required: true
              ),
            responses: %{
              200 =>
                {"Authenticated", "application/json", MaestroWeb.Schemas.BootstrapResponse},
              401 => {"Invalid token", "application/json", OpenApiSpex.JsonErrorResponse}
            }
          }
        },
```

Update `apps/core/lib/maestro_web/router.ex` session bootstrap route inside the `/api/v1` scope:

```elixir
    post "/session/bootstrap", SessionController, :bootstrap
```

Update `apps/core/lib/maestro_web/endpoint.ex` session options:

```elixir
  @session_options [
    store: :cookie,
    key: "_maestro_key",
    signing_salt: "maestro_session_signing_salt",
    same_site: "Lax",
    http_only: true,
    secure: Application.compile_env(:maestro, :secure_cookies, false),
    max_age: 60 * 60 * 24 * 30
  ]
```

Add to `apps/core/config/dev.exs`:

```elixir
config :maestro, secure_cookies: false
```

Add to `apps/core/config/test.exs`:

```elixir
config :maestro, secure_cookies: false
```

- [ ] **Step 4: Run migrations and tests**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix ecto.migrate
mix test test/maestro/installation_test.exs test/maestro_web/controllers/session_controller_test.exs
```

Expected: `4 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
git add apps/core/lib/maestro/installation.ex apps/core/lib/maestro/installation apps/core/priv/repo/migrations apps/core/lib/maestro_web/controllers/session_controller.ex apps/core/lib/maestro_web/schemas apps/core/lib/maestro_web/api_spec.ex apps/core/lib/maestro_web/router.ex apps/core/lib/maestro_web/endpoint.ex apps/core/config/dev.exs apps/core/config/test.exs apps/core/test
git commit -m "$(cat <<'EOF'
feat: exchange bootstrap token for local HttpOnly session

Persist installation session secrets in SQLite and expose the bootstrap API
that converts a one-time launcher token into an authenticated browser cookie.
EOF
)"
```

---

### Task 7: Loopback host enforcement, session requirement, and CSRF boundaries (TDD)

**Files:**
- Create: `apps/core/lib/maestro_web/plugs/loopback_only.ex`
- Create: `apps/core/lib/maestro_web/plugs/require_session.ex`
- Modify: `apps/core/lib/maestro_web/router.ex`
- Create: `apps/core/lib/maestro_web/controllers/protected_probe_controller.ex`
- Create: `apps/core/test/maestro_web/plugs/security_boundary_test.exs`

- [ ] **Step 1: Write failing security boundary tests**

Create `apps/core/test/maestro_web/plugs/security_boundary_test.exs`:

```elixir
defmodule MaestroWeb.SecurityBoundaryTest do
  use MaestroWeb.ConnCase, async: true

  alias Maestro.Installation

  test "rejects non-loopback host for API requests by default", %{conn: conn} do
    conn =
      conn
      |> put_req_header("host", "example.com")
      |> get(~p"/api/v1/health")

    assert json_response(conn, 403)["error"] == "loopback_only"
  end

  test "protected route requires authenticated session", %{conn: conn} do
    conn =
      conn
      |> put_req_header("host", "127.0.0.1")
      |> get(~p"/api/v1/session/me")

    assert json_response(conn, 401)["error"] == "unauthorized"
  end

  test "protected route accepts authenticated session", %{conn: conn} do
    {:ok, token} = Installation.issue_bootstrap_token()

    conn =
      conn
      |> put_req_header("host", "127.0.0.1")
      |> post(~p"/api/v1/session/bootstrap", %{"token" => token})

    conn =
      build_conn()
      |> put_req_header("host", "127.0.0.1")
      |> recycle_cookies(conn)
      |> get(~p"/api/v1/session/me")

    assert json_response(conn, 200)["authenticated"] == true
  end

  test "state-changing protected route requires CSRF token", %{conn: conn} do
    {:ok, token} = Installation.issue_bootstrap_token()

    conn =
      conn
      |> put_req_header("host", "127.0.0.1")
      |> post(~p"/api/v1/session/bootstrap", %{"token" => token})

    conn =
      build_conn()
      |> put_req_header("host", "127.0.0.1")
      |> recycle_cookies(conn)
      |> post(~p"/api/v1/session/probe", %{})

    assert json_response(conn, 403)["error"] == "csrf_invalid"
  end
end
```

- [ ] **Step 2: Run tests to verify they fail**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix test test/maestro_web/plugs/security_boundary_test.exs
```

Expected: FAIL because plugs and probe routes are missing.

- [ ] **Step 3: Implement plugs and protected pipeline**

Create `apps/core/lib/maestro_web/plugs/loopback_only.ex`:

```elixir
defmodule MaestroWeb.Plugs.LoopbackOnly do
  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    if allowed_host?(conn.host) or Application.get_env(:maestro, :allow_non_loopback, false) do
      conn
    else
      conn
      |> put_resp_content_type("application/json")
      |> send_resp(403, Jason.encode!(%{error: "loopback_only"}))
      |> halt()
    end
  end

  defp allowed_host?(host) when host in ["127.0.0.1", "localhost", "::1"], do: true
  defp allowed_host?(_), do: false
end
```

Create `apps/core/lib/maestro_web/plugs/require_session.ex`:

```elixir
defmodule MaestroWeb.Plugs.RequireSession do
  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    if get_session(conn, :authenticated) == true do
      conn
    else
      conn
      |> put_resp_content_type("application/json")
      |> send_resp(401, Jason.encode!(%{error: "unauthorized"}))
      |> halt()
    end
  end
end
```

Create `apps/core/lib/maestro_web/controllers/protected_probe_controller.ex`:

```elixir
defmodule MaestroWeb.ProtectedProbeController do
  use MaestroWeb, :controller

  def me(conn, _params) do
    json(conn, %{authenticated: true})
  end

  def mutate(conn, _params) do
    json(conn, %{accepted: true})
  end
end
```

Replace `apps/core/lib/maestro_web/router.ex` with:

```elixir
defmodule MaestroWeb.Router do
  use MaestroWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
    plug OpenApiSpex.Plug.PutApiSpec, module: MaestroWeb.ApiSpec
    plug MaestroWeb.Plugs.LoopbackOnly
  end

  pipeline :browser do
    plug :accepts, ["html"]
    plug MaestroWeb.Plugs.LoopbackOnly
    plug :fetch_session
    plug :fetch_flash
    plug :protect_from_forgery
  end

  pipeline :api_public do
    plug :fetch_session
  end

  pipeline :api_authenticated do
    plug :fetch_session
    plug MaestroWeb.Plugs.RequireSession
  end

  pipeline :api_authenticated_mutating do
    plug :fetch_session
    plug :protect_from_forgery
    plug MaestroWeb.Plugs.RequireSession
  end

  scope "/api/v1", MaestroWeb do
    pipe_through [:api, :api_public]

    get "/health", HealthController, :show
    post "/session/bootstrap", SessionController, :bootstrap
    get "/openapi", OpenApiSpex.Plug.RenderSpec, []
  end

  scope "/api/v1", MaestroWeb do
    pipe_through [:api, :api_authenticated]

    get "/session/me", ProtectedProbeController, :me
  end

  scope "/api/v1", MaestroWeb do
    pipe_through [:api, :api_authenticated_mutating]

    post "/session/probe", ProtectedProbeController, :mutate
  end

  scope "/", MaestroWeb do
    pipe_through :browser

    get "/*path", PageController, :index
  end
end
```

Update `apps/core/lib/maestro_web/endpoint.ex` to translate CSRF failures into JSON for API routes by adding before the router:

```elixir
  plug :csrf_json_wrapper
  plug MaestroWeb.Router

  defp csrf_json_wrapper(conn, opts) do
    try do
      plug_call(Plug.CSRFProtection, conn, opts)
    rescue
      e in Plug.CSRFProtection.InvalidCSRFTokenError ->
        conn
        |> put_resp_content_type("application/json")
        |> send_resp(403, Jason.encode!(%{error: "csrf_invalid"}))
        |> halt()
    end
  end

  defp plug_call(module, conn, opts), do: module.call(conn, module.init(opts))
```

- [ ] **Step 4: Run tests to verify they pass**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix test test/maestro_web/plugs/security_boundary_test.exs
```

Expected: `4 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
git add apps/core/lib/maestro_web/plugs apps/core/lib/maestro_web/controllers/protected_probe_controller.ex apps/core/lib/maestro_web/router.ex apps/core/lib/maestro_web/endpoint.ex apps/core/test/maestro_web/plugs/security_boundary_test.exs
git commit -m "$(cat <<'EOF'
feat: enforce loopback, session, and CSRF API boundaries

Separate public bootstrap routes from authenticated and mutating pipelines so
later command endpoints inherit the correct local-only security controls.
EOF
)"
```

---

### Task 8: Export OpenAPI JSON and generate strict frontend API types (TDD)

**Files:**
- Create: `apps/core/lib/mix/tasks/maestro.openapi.export.ex`
- Modify: `apps/web/package.json`
- Create: `apps/web/src/api/generated.ts` (generated output)
- Create: `apps/web/src/api/client.ts`
- Create: `apps/web/src/api/health.ts`
- Create: `apps/web/scripts/check-generated-api.mjs`
- Create: `apps/web/src/api/health.test.ts`

- [ ] **Step 1: Write failing frontend API helper test**

Create `apps/web/src/api/health.test.ts`:

```typescript
import { afterEach, describe, expect, it, vi } from "vitest";

import { fetchHealth } from "./health";

describe("fetchHealth", () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it("parses a successful health response", async () => {
    vi.stubGlobal(
      "fetch",
      vi.fn().mockResolvedValue({
        ok: true,
        status: 200,
        json: async () => ({
          status: "ok",
          service: "maestro",
          version: "0.1.0",
        }),
      }),
    );

    const result = await fetchHealth();

    expect(result).toEqual({
      status: "ok",
      service: "maestro",
      version: "0.1.0",
    });
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/web
pnpm run test src/api/health.test.ts
```

Expected: FAIL because `./health` and generated types do not exist.

- [ ] **Step 3: Add OpenAPI export task and generation scripts**

Create `apps/core/lib/mix/tasks/maestro.openapi.export.ex`:

```elixir
defmodule Mix.Tasks.Maestro.Openapi.Export do
  use Mix.Task

  @shortdoc "Exports the Maestro OpenAPI document to priv/static/openapi.json"

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.start")

    spec = MaestroWeb.ApiSpec.spec()
    json = OpenApiSpex.OpenApi.to_map(spec) |> Jason.encode!(pretty: true)
    path = Path.join([Application.app_dir(:maestro, "priv/static"), "openapi.json"])

    File.mkdir_p!(Path.dirname(path))
    File.write!(path, json)

    Mix.shell().info("Wrote #{path}")
  end
end
```

Add to `apps/web/package.json` devDependencies and scripts:

```json
{
  "devDependencies": {
    "openapi-typescript": "latest"
  },
  "scripts": {
    "generate:api": "openapi-typescript ../core/priv/static/openapi.json -o src/api/generated.ts",
    "check:generated-api": "node ./scripts/check-generated-api.mjs"
  }
}
```

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix maestro.openapi.export
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/web
pnpm install
pnpm run generate:api
```

Expected: `apps/core/priv/static/openapi.json` and `apps/web/src/api/generated.ts` are created.

Create `apps/web/scripts/check-generated-api.mjs`:

```javascript
import { readFileSync } from "node:fs";

const generated = readFileSync(new URL("../src/api/generated.ts", import.meta.url), "utf8");

if (!generated.includes("getHealth")) {
  console.error("generated.ts is missing getHealth types");
  process.exit(1);
}

if (!generated.includes("postSessionBootstrap")) {
  console.error("generated.ts is missing postSessionBootstrap types");
  process.exit(1);
}

console.log("generated API types look current");
```

Create `apps/web/src/api/client.ts`:

```typescript
import type { paths } from "./generated";

export type ApiPaths = paths;

export interface ApiGetInit extends RequestInit {
  readonly query?: Readonly<Record<string, string>>;
}

export async function apiGet<Path extends keyof paths>(
  path: Path,
  init: ApiGetInit = {},
): Promise<unknown> {
  const { query, ...requestInit } = init;
  const search = new URLSearchParams(query).toString();
  const requestPath = search.length === 0 ? String(path) : `${String(path)}?${search}`;

  const response = await fetch(requestPath, {
    ...requestInit,
    method: "GET",
    credentials: "include",
    headers: {
      Accept: "application/json",
      ...requestInit.headers,
    },
  });

  if (!response.ok) {
    throw new Error(`Request failed with status ${String(response.status)}`);
  }

  return response.json();
}
```

Domain helpers such as `fetchHealth/0` perform runtime validation on the `unknown` JSON body before returning typed values, so feature code never uses assertions.

Create `apps/web/src/api/health.ts`:

```typescript
import { apiGet } from "./client";
import type { components } from "./generated";

type HealthResponse = components["schemas"]["HealthResponse"];

function isHealthResponse(value: unknown): value is HealthResponse {
  if (typeof value !== "object" || value === null) {
    return false;
  }

  if (!("status" in value) || !("service" in value) || !("version" in value)) {
    return false;
  }

  const status = value.status;
  const service = value.service;
  const version = value.version;

  if (status !== "ok" || service !== "maestro" || typeof version !== "string") {
    return false;
  }

  return true;
}

export async function fetchHealth(): Promise<HealthResponse> {
  const body: unknown = await apiGet("/api/v1/health");

  if (!isHealthResponse(body)) {
    throw new Error("Health response did not match the expected schema");
  }

  return body;
}
```

- [ ] **Step 4: Run generation check and tests**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/web
pnpm run check:generated-api
pnpm run test src/api/health.test.ts
pnpm run typecheck
```

Expected: generation check prints success; tests and typecheck pass.

- [ ] **Step 5: Commit**

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
git add apps/core/lib/mix/tasks/maestro.openapi.export.ex apps/web/package.json apps/web/scripts/check-generated-api.mjs apps/web/src/api
git commit -m "$(cat <<'EOF'
feat: export OpenAPI and generate strict frontend API types

Make the Elixir OpenAPI document the single contract source and generate React
request/response types so UI code cannot drift from the versioned JSON API.
EOF
)"
```

---

### Task 9: React shell displays live health status (TDD)

**Files:**
- Modify: `apps/web/src/App.tsx`
- Modify: `apps/web/src/App.test.tsx`
- Create: `apps/web/src/components/HealthStatus.tsx`
- Create: `apps/web/src/components/HealthStatus.test.tsx`

- [ ] **Step 1: Write failing component test**

Create `apps/web/src/components/HealthStatus.test.tsx`:

```typescript
import { render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";

import { HealthStatus } from "./HealthStatus";

vi.mock("../api/health", () => ({
  fetchHealth: vi.fn().mockResolvedValue({
    status: "ok",
    service: "maestro",
    version: "0.1.0",
  }),
}));

describe("HealthStatus", () => {
  it("renders the API health summary", async () => {
    render(<HealthStatus />);

    expect(await screen.findByText("API status: ok")).toBeInTheDocument();
    expect(screen.getByText("Version: 0.1.0")).toBeInTheDocument();
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/web
pnpm run test src/components/HealthStatus.test.tsx
```

Expected: FAIL because `HealthStatus` component does not exist.

- [ ] **Step 3: Implement health status component and wire App**

Create `apps/web/src/components/HealthStatus.tsx`:

```tsx
import { useEffect, useState } from "react";

import { fetchHealth } from "../api/health";

type ViewState =
  | { kind: "loading" }
  | { kind: "ready"; status: "ok"; version: string }
  | { kind: "error"; message: string };

function renderState(state: ViewState) {
  switch (state.kind) {
    case "loading":
      return <p>Checking API health…</p>;
    case "ready":
      return (
        <>
          <p>API status: {state.status}</p>
          <p>Version: {state.version}</p>
        </>
      );
    case "error":
      return <p role="alert">Health check failed: {state.message}</p>;
    default: {
      const exhaustiveCheck: never = state;
      return exhaustiveCheck;
    }
  }
}

export function HealthStatus() {
  const [state, setState] = useState<ViewState>({ kind: "loading" });

  useEffect(() => {
    let cancelled = false;

    const load = async () => {
      try {
        const health = await fetchHealth();

        if (!cancelled) {
          setState({
            kind: "ready",
            status: health.status,
            version: health.version,
          });
        }
      } catch (error) {
        if (!cancelled) {
          const message = error instanceof Error ? error.message : "unknown error";
          setState({ kind: "error", message });
        }
      }
    };

    void load();

    return () => {
      cancelled = true;
    };
  }, []);

  return <section aria-label="API health">{renderState(state)}</section>;
}
```

Replace `apps/web/src/App.tsx`:

```tsx
import { HealthStatus } from "./components/HealthStatus";

function App() {
  return (
    <main>
      <h1>Maestro</h1>
      <p>Local engineering review control plane</p>
      <HealthStatus />
    </main>
  );
}

export default App;
```

Update `apps/web/src/App.test.tsx` to mock health fetch:

```typescript
import { render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";

import App from "./App";

vi.mock("./api/health", () => ({
  fetchHealth: vi.fn().mockResolvedValue({
    status: "ok",
    service: "maestro",
    version: "0.1.0",
  }),
}));

describe("App", () => {
  it("renders the Maestro shell heading", async () => {
    render(<App />);

    expect(
      screen.getByRole("heading", { name: "Maestro" }),
    ).toBeInTheDocument();

    expect(await screen.findByText("API status: ok")).toBeInTheDocument();
  });
});
```

- [ ] **Step 4: Run tests**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/web
pnpm run test
pnpm run lint
pnpm run typecheck
```

Expected: all commands exit `0`.

- [ ] **Step 5: Commit**

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
git add apps/web/src/App.tsx apps/web/src/App.test.tsx apps/web/src/components
git commit -m "$(cat <<'EOF'
feat: show live API health status in the React shell

Prove the generated client wiring by rendering health data in the initial UI
while keeping view-state transitions exhaustive and assertion-free.
EOF
)"
```

---

### Task 10: Phoenix serves compiled React assets and bootstrap redirect (TDD)

**Files:**
- Modify: `apps/core/lib/maestro_web/controllers/page_controller.ex`
- Create: `apps/core/lib/maestro_web/controllers/bootstrap_redirect_controller.ex`
- Modify: `apps/core/lib/maestro_web/router.ex`
- Modify: `apps/core/lib/maestro_web/endpoint.ex`
- Modify: `apps/core/mix.exs`
- Create: `apps/core/test/maestro_web/controllers/page_controller_test.exs`

- [ ] **Step 1: Write failing page controller test**

Create `apps/core/test/maestro_web/controllers/page_controller_test.exs`:

```elixir
defmodule MaestroWeb.PageControllerTest do
  use MaestroWeb.ConnCase, async: true

  @tag :requires_compiled_assets
  test "GET / serves the React index.html", %{conn: conn} do
    conn =
      conn
      |> put_req_header("host", "127.0.0.1")
      |> get("/")

    assert html_response(conn, 200) =~ "Maestro"
  end
end
```

- [ ] **Step 2: Build frontend assets**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/web
pnpm run build
```

Expected: `apps/core/priv/static/index.html` exists.

- [ ] **Step 3: Implement static hosting and bootstrap redirect**

Replace `apps/core/lib/maestro_web/controllers/page_controller.ex`:

```elixir
defmodule MaestroWeb.PageController do
  use MaestroWeb, :controller

  def index(conn, _params) do
    conn
    |> put_resp_content_type("text/html")
    |> send_file(200, static_path(conn, "index.html"))
  end
end
```

Create `apps/core/lib/maestro_web/controllers/bootstrap_redirect_controller.ex`:

```elixir
defmodule MaestroWeb.BootstrapRedirectController do
  use MaestroWeb, :controller

  alias Maestro.Installation

  def show(conn, %{"token" => token}) do
    case Installation.exchange_bootstrap_token(token) do
      {:ok, _session_secret} ->
        conn
        |> configure_session(renew: true)
        |> put_session(:authenticated, true)
        |> redirect(to: "/")

      {:error, :invalid_token} ->
        conn
        |> put_status(:unauthorized)
        |> text("Invalid or expired bootstrap token")
    end
  end
end
```

Update `apps/core/lib/maestro_web/router.ex` browser scope:

```elixir
  scope "/", MaestroWeb do
    pipe_through :browser

    get "/bootstrap", BootstrapRedirectController, :show
    get "/*path", PageController, :index
  end
```

Ensure `apps/core/lib/maestro_web/endpoint.ex` includes:

```elixir
  plug Plug.Static,
    at: "/",
    from: :maestro,
    gzip: false,
    only: MaestroWeb.static_paths()
```

Add to `apps/core/lib/maestro_web.ex` `static_paths/0`:

```elixir
  def static_paths, do: ~w(assets fonts images favicon.ico index.html robots.txt vite.svg openapi.json)
```

Add release asset alias in `apps/core/mix.exs`:

```elixir
  defp aliases do
    [
      setup: ["deps.get", "ecto.setup"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],
      "assets.deploy": [
        cmd("pnpm --dir ../web run build"),
        "maestro.openapi.export"
      ]
    ]
  end
```

- [ ] **Step 4: Run page test and manual smoke**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix test test/maestro_web/controllers/page_controller_test.exs --include requires_compiled_assets
```

Expected: `1 test, 0 failures`.

Manual smoke:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
mix phx.server
```

In another terminal:

```bash
curl -s -H 'Host: 127.0.0.1' http://127.0.0.1:4000/api/v1/health
curl -s -H 'Host: 127.0.0.1' http://127.0.0.1:4000/ | head -n 5
```

Expected: health JSON returns `"status":"ok"`; HTML response includes the React bundle markup.

- [ ] **Step 5: Commit**

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
git add apps/core/lib/maestro_web/controllers/page_controller.ex apps/core/lib/maestro_web/controllers/bootstrap_redirect_controller.ex apps/core/lib/maestro_web/router.ex apps/core/lib/maestro_web/endpoint.ex apps/core/lib/maestro_web.ex apps/core/mix.exs apps/core/test/maestro_web/controllers/page_controller_test.exs
git commit -m "$(cat <<'EOF'
feat: serve compiled React assets and bootstrap redirect

Host the Vite production build from Phoenix static files and support launcher
URLs that exchange a bootstrap token before loading the SPA shell.
EOF
)"
```

---

### Task 11: Root format, lint, typecheck, test, and build commands

**Files:**
- Modify: `justfile`
- Modify: `apps/core/.formatter.exs`
- Modify: `apps/web/package.json`
- Create: `apps/web/.prettierrc.json`

- [ ] **Step 1: Add Elixir formatter config**

Create `apps/core/.formatter.exs`:

```elixir
[
  inputs: ["{mix,.formatter}.exs", "{config,lib,test}/**/*.{ex,exs}"]
]
```

Create `apps/web/.prettierrc.json`:

```json
{
  "singleQuote": false
}
```

- [ ] **Step 2: Finalize just recipes**

Replace root `justfile` with:

```make
set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

setup:
    mise install
    mix local.hex --force
    mix local.rebar --force
    mix archive.install hex phx_new --force
    pnpm install --dir apps/web
    mix setup --cwd apps/core
    mix ecto.migrate --cwd apps/core

format-check:
    mix format --check-formatted --dot-formatter apps/core/.formatter.exs
    pnpm --dir apps/web run format:check

lint:
    mix compile --warnings-as-errors --cwd apps/core
    pnpm --dir apps/web run lint
    pnpm --dir apps/web run check:generated-api

typecheck:
    pnpm --dir apps/web run typecheck

test:
    mix test --cwd apps/core
    pnpm --dir apps/web run test

build:
    pnpm --dir apps/web run build
    mix assets.deploy --cwd apps/core
    mix compile --cwd apps/core

openapi-generate:
    mix maestro.openapi.export --cwd apps/core
    pnpm --dir apps/web run generate:api

dev:
    pnpm --dir apps/web run build
    mix phx.server --cwd apps/core

start: dev
```

- [ ] **Step 3: Run the full root verification suite**

Run:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
just setup
just format-check
just lint
just typecheck
just test
just build
```

Expected:

- `just setup` installs tools, deps, and migrates SQLite without error
- `just format-check` exits `0`
- `just lint` exits `0` and prints `generated API types look current`
- `just typecheck` exits `0`
- `just test` reports all ExUnit and Vitest suites passing
- `just build` leaves compiled BEAM files and `apps/core/priv/static/index.html` in place

- [ ] **Step 4: Commit**

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
git add justfile apps/core/.formatter.exs apps/web/.prettierrc.json apps/web/package.json
git commit -m "$(cat <<'EOF'
build: add root format, lint, typecheck, test, and build commands

Converge verification entrypoints required by the MVP roadmap so every later
plan can prove correctness from the repository root with one command set.
EOF
)"
```

---

## Final Verification

Run the full acceptance sequence:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro
just setup
just format-check
just lint
just typecheck
just test
just build
MAESTRO_DATA_DIR="$(mktemp -d /tmp/maestro-test.XXXXXX)" mix phx.server --cwd apps/core
```

In a second terminal:

```bash
BOOTSTRAP_JSON=$(curl -s -H 'Host: 127.0.0.1' -X POST http://127.0.0.1:4000/api/v1/session/bootstrap -H 'content-type: application/json' -d '{"token":"REPLACE_WITH_ISSUED_TOKEN"}')
curl -s -H 'Host: 127.0.0.1' http://127.0.0.1:4000/api/v1/health
curl -s -H 'Host: 127.0.0.1' http://127.0.0.1:4000/ | head -n 10
curl -s -H 'Host: example.com' http://127.0.0.1:4000/api/v1/health
```

Issue a bootstrap token from IEx while the server runs:

```bash
cd /Users/nrandriantsarafara/Works/sandbox/maestro/apps/core
iex -S mix
```

```elixir
{:ok, token} = Maestro.Installation.issue_bootstrap_token()
IO.puts(token)
```

Use that token in the `curl` bootstrap command above.

Expected outcomes:

- `just test` passes all Elixir and React tests
- `GET /api/v1/health` on `127.0.0.1` returns `{"status":"ok","service":"maestro","version":...}`
- `POST /api/v1/session/bootstrap` returns `{"status":"authenticated","csrf_token":...}` and sets `_maestro_key`
- `GET /api/v1/session/me` without a cookie returns `401 unauthorized`
- `GET /api/v1/session/me` after bootstrap returns `{"authenticated":true}`
- `POST /api/v1/session/probe` without CSRF returns `403 csrf_invalid`
- `GET /` serves the compiled React shell showing `Maestro` and `API status: ok` after assets are built
- `GET /bootstrap?token=...` redirects to `/` with an authenticated session
- Non-loopback host `example.com` receives `403 loopback_only`
- `apps/web/src/api/generated.ts` contains `getHealth` and `postSessionBootstrap` types produced from exported OpenAPI
- `Maestro.RuntimePaths.data_dir/1` resolves `MAESTRO_DATA_DIR` override and platform default paths

## What Demonstrably Works After This Plan

1. A fresh clone can install pinned dev tools with `mise` and bootstrap both runtimes with `just setup`.
2. Phoenix runs locally on loopback with SQLite persistence and platform-aware runtime data paths.
3. The versioned JSON API exposes `GET /api/v1/health` and `POST /api/v1/session/bootstrap`, documented in OpenAPI and covered by ExUnit tests.
4. Local session security boundaries are enforced: loopback-only access by default, bootstrap-token-to-cookie exchange, authenticated reads, and CSRF protection for mutating routes.
5. The React strict-TypeScript shell builds, tests cleanly, renders live health status, and is served from `apps/core/priv/static` by Phoenix.
6. Frontend API types are generated from the exported OpenAPI document; handwritten response shapes are not used in feature code.
7. Root `just format-check`, `just lint`, `just typecheck`, `just test`, and `just build` all pass, giving later roadmap plans a verified polyglot foundation.

