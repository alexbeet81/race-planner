# race-planner

Rails 8 app for planning endurance races: a race has drivers, stints (who drives when) and each
driver's availability windows.

## Stack
- Ruby 3.4.13, Rails 8.0, PostgreSQL 18 (`pg`), Puma, Propshaft
- Hotwire (Turbo + Stimulus) via importmap; no Node/npm build for the app
- Tailwind CSS via `tailwindcss-rails` (source: `app/assets/tailwind/application.css`, output: `app/assets/builds/`)
- Solid Cache / Queue / Cable (separate production databases: `db/*_schema.rb`)
- Deploy: Kamal (`config/deploy.yml`, `.kamal/`), production image from the root `Dockerfile`

## Commands
- `bin/dev`: Rails server on port 3000 plus `tailwindcss:watch` (Procfile.dev, via foreman)
- `bin/setup --skip-server`: install gems and prepare the database
- `bin/rails test` / `bin/rails test:system`: Minitest; system tests use Selenium headless Chrome
- `bin/rubocop`: lint (rubocop-rails-omakase)
- `bin/brakeman --no-pager`, `bin/importmap audit`: security scans (run in CI, `.github/workflows/ci.yml`)

## Domain
- `Race` has many `Driver`, `Stint`, `DriverAvailability` (all `dependent: :destroy`)
- `Stint` belongs to a race and optionally a driver
- `DriverAvailability` belongs to a driver and race; `status` enum `open | tentative | blocked`;
  requires `window_start_at` and `window_end_at`
- Routes nest under `resources :races` with `shallow: true`; availability is at `/races/:race_id/availability`
  with `POST toggle_slot`. Root is `races#index`.

## Dev container
- `.devcontainer/` is a compose setup: `rails-app`, `postgres` (18), `selenium`. Workspace: `/workspaces/race-planner`.
- `config/database.yml` reads `DB_HOST`/`DB_USERNAME`/`DB_PASSWORD` only when `DB_HOST` is set (devcontainer);
  outside it, Postgres is reached via the local socket as before.
- `test/application_system_test_case.rb` uses the remote `selenium` browser when `CAPYBARA_SERVER_PORT` is set.
- Claude user settings are committed in `.devcontainer/config/claude/settings.json` and mounted over `~/.claude`
  (`CLAUDE_CONFIG_DIR`). Runtime files in that folder (credentials, sessions, caches) are gitignored: never commit them.

## Conventions
- Never read or commit `.env*` or `config/master.key`.
- Keep the production `Dockerfile` and `.devcontainer/Dockerfile` separate; `.dockerignore` excludes `.devcontainer/`.

## Agent skills

### Issue tracker

Issues live in GitHub Issues for alexbeet81/race-planner (`gh` CLI). See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.
