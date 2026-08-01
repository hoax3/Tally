# Tally

**Hourly time capture for people who bill by the hour — while the work is still fresh.**

Tally is a native macOS menubar app. During your workday it pops a small card at the top of each hour with 2–3 AI-suggested descriptions of what you just did (from active apps, optional window titles, and calendar events). You confirm or edit in a few seconds. Entries live in a local SQLite database and can export to Harvest (or CSV).

The premise: reconstructing a day from memory at 5pm systematically loses billable time. Capture is cheap enough that it happens in the moment.

| | |
|---|---|
| **Status** | Open source · pre-v1.0 (feature-complete for Harvest + morning brief; Sparkle / notarized DMG still in progress) |
| **Platform** | macOS 26+ (Apple Intelligence / Foundation Models baseline) |
| **License** | [MIT](LICENSE) |
| **Repo codename** | `billy-ng` (folder name; product name is Tally) |

---

## Why not a GitHub Wiki?

Tally’s docs are already large (design spec, phase plans, as-built matrix). A **Wiki is the wrong home** for that material:

| | **In-repo `docs/` (what we use)** | **GitHub Wiki** |
|---|---|---|
| Versioned with code | Yes — same commit as the behavior | Separate git repo; drifts easily |
| Reviewable | PRs, blame, CI | Weak / awkward for contributors |
| Discoverable | Linked from README; searchable in clone | Hidden behind a Wiki tab |
| Agent / contributor friendly | Paths are stable | Clone URL is different |

**Rule of thumb for this project:**

- **`README.md`** — landing page: what it is, install, privacy, build, contribute, links out.
- **`docs/superpowers/`** — deep product + engineering truth (spec, plans, as-built).
- **`docs/legal/`** — privacy policy (when added for release).
- **Not a Wiki** — don’t duplicate the above there.

If the README ever feels too long, split user guides into `docs/user/` and keep the README as the table of contents — still not a Wiki.

---

## Features

### Hourly check-in
- Fires on a configurable cadence (hourly / 30‑min / custom) inside your workday window
- Notch card on notched MacBooks; centered HUD pill on other displays
- Suggestions from on-device Apple Intelligence (default), Claude, OpenAI, Ollama, or LM Studio
- Prefetch near the end of the hour so the card feels instant
- Idle / away detection when the hour had little activity
- Auto-draft after a short timeout if you ignore the card
- Wake catch-up for missed hours after sleep

### History & schedule
- Today / history view with edit, billable flag, status
- Lunch break + quiet windows suppress check-ins
- Launch at login, menubar icon styles, missed-hour and sync-issue badges

### Morning brief (composable)
- Optional daily brief: **today’s agenda**, **yesterday in numbers**, **suggested focus** (LLM)
- Toggle each block in Settings → Schedule

### Export
- **Harvest** — PAT connect, project/task mapping rules, manual export, optional auto-push on confirm
- **CSV** — no credentials
- Toggl / Clio — post-v1 (same `TimeEntrySink` surface; PRs welcome)

### Privacy posture
- Data stays on your Mac by default (`~/Library/Application Support/Tally/`)
- Window titles and calendar titles are opt-in toggles
- Cloud LLMs only if you choose them and paste your own key (BYOK)
- Settings → AI privacy panel shows the last LLM request payload
- No telemetry in the tree today; optional opt-in crash reporting may land at release

---

## Requirements

- **macOS 26** or later (package platform + `LSMinimumSystemVersion`)
- Xcode / Swift 6.2 toolchain (SwiftPM)
- Optional: Accessibility (window titles), Calendar (agenda / event context), network (cloud LLM / Harvest)
- Optional: Apple Intelligence enabled for on-device suggestions

---

## Run from source

```bash
git clone <this-repo-url>
cd billy-ng   # or your clone directory name

# Debug .app (self-signed with local "Tally Dev" identity when available)
./scripts/build-app.sh debug --open
```

Release-shaped local build (no notarization):

```bash
./scripts/build-app.sh release --open
```

First launch runs the setup wizard (permissions → AI provider → workday).

### Tests

```bash
cd Packages/TallyCore && swift test
cd Apps/Tally && swift test
```

Live on-device Foundation Models check (optional, local only):

```bash
cd Packages/TallyCore
TALLY_LIVE_FM=1 swift test --filter liveCompleteWithRealisticFixture
```

### Distribution scripts (pre-v1)

| Script | Purpose |
|--------|---------|
| `scripts/build-app.sh` | Assemble `Apps/Tally/build/Tally.app` |
| `scripts/dist.sh` | Developer ID sign + notarize + DMG (needs env vars; see script header) |

Sparkle auto-update is still a **stub** — wiring is tracked in [Phase 1E](docs/superpowers/plans/2026-05-28-tally-phase1e-finish-1b1d.md). Signed public releases will use GitHub Releases + an in-repo appcast once that lands.

---

## Using Tally (quick tour)

1. **Menubar icon** — open history, settings, manual log, sample/real check-in, Harvest/CSV export, morning brief (debug).
2. **Check-in card** — pick a suggestion, edit, skip, or let auto-draft fire.
3. **Settings**
   - **General** — login item, menubar appearance, sound, theme
   - **Schedule** — workday, cadence, lunch, quiet windows, morning brief blocks
   - **AI** — provider, keys, context toggles, privacy panel
   - **Integrations** — Harvest PAT, mapping, auto-push; CSV via menubar
   - **About** — version, updates (stub until Sparkle), data export/delete
4. **Morning brief** — enable under Schedule; fires once per workday at the configured time.

---

## Architecture (short)

SwiftPM layout:

```
Packages/TallyCore/     Shared libraries
  TallyKit/             Domain types (TimeEntry, ContextWindow, …)
  TallyStore/           GRDB + Keychain
  ContextObservers/     Active app, Accessibility, EventKit, ring buffer
  SuggestionEngine/     LLM providers + prompts
  Scheduler/            Workday gating, check-in cadence, catch-up detect
  ExportSinks/          TimeEntrySink + Harvest mapping engine
  TallyTesting/         Fixtures, MockLLMProvider

Apps/Tally/             Menubar app (AppKit + SwiftUI)
  Orchestrator/         Check-in, catch-up, morning brief, prefetch
  Notch/                Presenter, cards, HUD
  Integrations/         Harvest client, CSV, review UI
  Windows/, History/, Wizard/, Menubar/, State/
```

Boundaries are protocol-driven so new export sinks and providers plug in without rewriting the shell.

**Ground truth for “what’s actually built”:**  
[docs/superpowers/2026-05-21-tally-as-built.md](docs/superpowers/2026-05-21-tally-as-built.md)

**Product intent (may lead or lag the code):**  
[docs/superpowers/specs/2026-05-06-tally-design.md](docs/superpowers/specs/2026-05-06-tally-design.md)

When they disagree, trust the as-built doc until the spec is revised.

---

## Roadmap

| Phase | State |
|-------|--------|
| 1A–1D Core app, scheduler, catch-up, polish stubs | Done |
| 2 Harvest export | Done |
| 3A Composable morning brief | Done |
| **1E** Real Sparkle, app icon, help intro, UX polish, perf audit | **Next** |
| **v1.0** Public release: notarized DMG, appcast, privacy policy, README polish | After 1E |
| Post-v1 Toggl / Clio, optional Mac App Store | Later |

Freemium / paid Pro was considered and **cancelled** — Tally stays free and open source under MIT.

Detailed plans live under [`docs/superpowers/plans/`](docs/superpowers/plans/).

---

## Contributing

Issues and PRs are welcome. Practical notes:

1. Read the [as-built](docs/superpowers/2026-05-21-tally-as-built.md) before large changes so you don’t re-plan work that’s already shipped.
2. Prefer small PRs that match existing module boundaries (`TallyKit` has no I/O; UI stays in `Apps/Tally`).
3. Run `swift test` in both packages before opening a PR.
4. Don’t commit secrets (`.env`, Keychain dumps, Harvest PATs, signing certs).
5. New integrations should implement `TimeEntrySink` rather than forking Harvest-only paths.

Good first areas: Toggl/Clio sinks, empty-state copy, tests, docs, Sparkle/release plumbing (1E / v1 plans).

---

## Privacy & data

- **Local DB:** `~/Library/Application Support/Tally/tally.sqlite`
- **Settings:** app preferences (UserDefaults) + API keys / tokens in Keychain
- **Delete everything:** Settings → About → delete data (use carefully)
- Full user-facing privacy policy will land under `docs/legal/` before the public v1 cut

Tally does **not** read file contents, browser page bodies, messages, keystrokes, or the clipboard. Calendar attendees are not sent to LLMs.

---

## License

[MIT](LICENSE) — Copyright © 2026 Justin Begley.

You can use, modify, and redistribute freely, including in commercial products, with the license notice retained.
