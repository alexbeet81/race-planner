# Race Planner

Plan and run a sim-racing team's endurance race: who drives when, how much fuel each stint needs, and how the plan holds up once the race is underway.

> **Status: early work in progress.** A side project built with a teammate. Not deployed yet, and things will change.

## What it does

- **Races without accounts.** Anyone can create a race and share it with the team through its Share Link, an unguessable URL that gives edit access. Your browser remembers the races you've created or opened, so a lost link isn't a lost race. A race can also have a password, so a leaked link alone opens nothing.
- **Drivers.** Add the team's drivers with their time zone, colour and stint limit.
- **Reference laps.** Each driver enters lap times for different times of day, in standard and fuel-save modes. Missing ones are estimated from the nearest lap they've entered.
- **A calculated schedule.** Stints, planned ends and the fuel needed for the last stint are worked out from the race settings, drivers and reference laps. You choose who drives each stint and how; the times are never typed in by hand.
- **During the race.** Record when each stint actually ended, and the rest of the schedule moves to match.
- **Availability.** Each driver marks the 30-minute slots they can drive, and the stints page warns when a stint is given to someone who isn't available.
- **Fair share.** Tracks the minimum laps each driver has to complete, with a race summary.
- **Live updates.** Every open page of a race updates when a teammate changes it.
- **Copy a race** to start planning the next event.

## Built with

Ruby 3.4, Rails 8.1, PostgreSQL, Hotwire (Turbo Streams and Stimulus), Tailwind CSS, and Solid Queue, Solid Cache and Solid Cable. Tests use Minitest, with system tests in the browser. CI runs Brakeman, an importmap audit, RuboCop and the test suite.

## How it's built

I'm building this entirely through an AI workflow with [Claude Code](https://claude.com/claude-code). I write the spec and make the decisions, Claude Code writes the code and tests, and I review every change before it's merged. Two things keep it on track:

- **A shared vocabulary.** [GLOSSARY.md](GLOSSARY.md) defines every term (Race, Stint, Planned End, Fair Share) and the words to avoid, so the code, the UI and the conversations with Claude Code all mean the same thing.
- **Recorded decisions.** [docs/adr](docs/adr) holds the main design decisions and their trade-offs, for example why the Share Link replaces accounts, and why the app stays on Hotwire instead of React or Vue.

## Running it locally

```bash
bin/setup        # install gems, prepare the database, then start the app (bin/dev)
```

After that, `bin/dev` starts the app and the Tailwind watcher. A dev container is included in `.devcontainer`.

## Tests

```bash
bin/rails test test:system
```

## Deploying

Render runs the root `Dockerfile` as one web service (`render.yaml`), auto-deploying every commit to `main`.
It uses one Neon Postgres database. Migrations run on boot (`bin/docker-entrypoint` runs `db:prepare`). Cache,
jobs and Action Cable are in-process, so keep it to one instance; queued jobs are lost on a restart.

One-time setup:

1. **Neon:** New project → newest Postgres → region AWS Europe Central 1 (Frankfurt), next to Render's
   `frankfurt` → Connect → turn **pooling off** (the host must not contain `-pooler`; migrations need a direct
   connection) → copy the connection string (`postgresql://…?sslmode=require`).
2. **Encryption keys:** run `bin/rails db:encryption:init` locally. It prints three values; don't put them in the
   repo. Save them in a password manager now, under these names:

   | Printed as | Env var |
   | --- | --- |
   | `primary_key` | `ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY` |
   | `deterministic_key` | `ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY` |
   | `key_derivation_salt` | `ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT` |

3. **Render:** New → Blueprint → pick this repo, branch `main` → paste the connection string into the `DATABASE_URL`
   field of Render's form and the three keys into theirs → Deploy Blueprint. `SECRET_KEY_BASE` is generated for you.
4. Wait for the service to show **Live** (its health check on `/up` passed).

**A service that already exists** doesn't ask for new env vars: add the three keys under the service's Environment
**before** deploying the version that needs them. Without them the app refuses to boot. That deploy's migration
encrypts the existing Race tokens; Share Links stay the same.

> **Losing the encryption keys loses every Race.** No Share Link can find its Race without the exact keys it was
> saved with, so keep the copy outside Render, and never change or regenerate them.

Secrets live only in Neon, Render and your password manager. If one leaks, rotate it there and update the env var in
Render, except the encryption keys: changing those makes every Race unreachable.

Smoke check:

- `https://<service>.onrender.com/up` returns 200. The free tier sleeps, so the first request can take a minute.
- `https://<service>.onrender.com/` loads the list of Remembered Races.
