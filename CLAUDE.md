# race-planner

Rails 8 app for planning endurance races: a race has drivers, stints (who drives when) and each
driver's availability windows.

## Stack
- Ruby 3.4.13, Rails 8.0, PostgreSQL 18 (`pg`), Puma, Propshaft
- Hotwire (Turbo + Stimulus) via importmap; no Node/npm build for the app
- Tailwind CSS via `tailwindcss-rails` (source: `app/assets/tailwind/application.css`, output: `app/assets/builds/`)
- Solid Cache / Queue / Cable (separate production databases: `db/*_schema.rb`)
- Deploy: Render Blueprint (`render.yaml`) builds the root `Dockerfile`; one Neon Postgres via `DATABASE_URL`.
  Production cache, jobs and cable are in-process (`memory_store`, `async`); see README "Deploying"

## Commands
- `bin/dev`: Rails server on port 3000 (`--no-log-to-stdout`, so a slow terminal never stalls a request), `tailwindcss:watch`, and `tail -F log/development.log` for the request logs (Procfile.dev, via foreman)
- `bin/setup --skip-server`: install gems and prepare the database
- `bin/rails test` / `bin/rails test:system`: Minitest; system tests use Selenium headless Chrome
- `bin/rubocop`: lint (rubocop-rails-omakase)
- `bin/brakeman --no-pager`, `bin/importmap audit`: security scans (run in CI, `.github/workflows/ci.yml`)

## Domain
- `Race` has many `Driver`, `Stint`, `DriverAvailability` (all `dependent: :destroy`)
- `Stint` belongs to a race and optionally a driver
- `DriverAvailability` belongs to a driver and race; `status` enum `open | tentative | blocked`;
  requires `window_start_at` and `window_end_at`
- A Race is reached only by its token (`to_param`), never its id (ADR 0001). Everything nests fully under
  `resources :races` (no `shallow`), so helpers are `race_stint_url(race, stint)` and so on. Availability is at
  `/races/:token/availability`
  where `POST` (create) sets one status over a range of half-hours (Set Availability). Root is `races#index`, which lists this browser's Remembered Races (encrypted cookie).
- A Race can have a Race Password on top of its Share Link. `ApplicationController#require_unlocked_race` checks it on every
  route with a Race token in its path; cable streams for a Race are named by `Race#live_stream`, never the bare token.
- The Availability page never reloads for an edit: wrap anything on it (or in the Race header) that an edit can change in
  `page_part` (`PagePartsHelper`), and saves and teammates' changes send only the parts whose version differs (`AvailabilityParts`).

## Dev container
- `.devcontainer/` is a compose setup: `rails-app`, `postgres` (18), `selenium`. Workspace: `/workspaces/race-planner`.
- `config/database.yml` reads `DB_HOST`/`DB_USERNAME`/`DB_PASSWORD` only when `DB_HOST` is set (devcontainer);
  outside it, Postgres is reached via the local socket as before.
- `test/application_system_test_case.rb` uses the remote `selenium` browser when `CAPYBARA_SERVER_PORT` is set.
- Claude user settings are committed in `.devcontainer/config/claude/settings.json` and mounted over `~/.claude`
  (`CLAUDE_CONFIG_DIR`). Runtime files in that folder (credentials, sessions, caches) are gitignored: never commit them.

## Conventions
- Never read or commit `.env*` or `config/master.key`.
- Comments are at most 2 lines and say why, not what; longer reasoning belongs in an ADR, `GLOSSARY.md` or the PR.
  `bin/check-comments` enforces it (CI, and a Claude Code hook after every edit).
- Keep the production `Dockerfile` and `.devcontainer/Dockerfile` separate; `.dockerignore` excludes `.devcontainer/`.

## Agent skills

### Issue tracker

Issues live in GitHub Issues for alexbeet81/race-planner (`gh` CLI). See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.
