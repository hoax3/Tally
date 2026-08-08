# ⏱️ Tally

**Hourly time capture for people who bill by the hour — while the work is still fresh.**

Tally is a native macOS menubar app. During your workday it presents a small card each hour with a few AI-suggested descriptions of what you just did (from active apps, optional window titles, and calendar events). Confirm or edit in a few seconds. Entries stay in a local SQLite database and can export to Harvest or CSV.

Reconstructing a day from memory at 5pm loses billable time. Tally makes capture cheap enough to do in the moment.

<p align="center">
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-22c55e?style=flat-square" />
  <img alt="Platform: macOS 26+" src="https://img.shields.io/badge/macOS-26%2B-0ea5e9?style=flat-square" />
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-f97316?style=flat-square" />
  <img alt="Status: pre-v1" src="https://img.shields.io/badge/status-pre--v1.0-a855f7?style=flat-square" />
</p>

Open source under [MIT](LICENSE).

---

## ✨ Features

### 🔔 Hourly check-in
- Configurable cadence (hourly / 30‑min / custom) inside your workday window
- Notch card on notched MacBooks; HUD pill on other displays
- Suggestions from Apple Intelligence, Claude, OpenAI, Ollama, or LM Studio
- Prefetch near the end of the hour
- Idle / away detection; auto-draft if you ignore the card
- Catch-up for missed hours after sleep

### 📅 Schedule & history
- Edit today’s entries; billable flag and status
- Lunch break and quiet windows suppress check-ins
- Launch at login; missed-hour and sync-issue menubar badges
- First-run wizard

### ☀️ Morning brief
Optional daily summary with toggleable blocks:
- 📆 Today’s agenda
- 📊 Yesterday in numbers
- 🎯 Suggested focus (LLM)

Configure under **Settings → Schedule**.

### 🚀 Export
- 🌾 **Harvest** — PAT, project/task mapping, manual export, optional auto-push
- 📄 **CSV** — no credentials
- 🔜 Toggl / Clio — planned post-v1 (PRs welcome)

---

## 🛡️ Privacy

Local-first by default.

| 🟢 On your Mac | 🟡 Only if you opt in |
|---|---|
| SQLite under Application Support | Window titles (Accessibility) |
| Settings and history | Calendar event titles |
| On-device Apple Intelligence / Ollama / LM Studio | Cloud LLMs (Claude / OpenAI) — you supply the API key |
| | Harvest sync (your PAT) |

**Settings → AI → Privacy panel** shows the last LLM request. Tally does not read file contents, browser page bodies, messages, keystrokes, or the clipboard. Calendar attendees are never sent to an LLM.

---

## 🧰 Requirements

- 🍎 macOS 26+ (Foundation Models / Apple Intelligence baseline)
- 🛠️ Xcode / Swift 6.2 toolchain
- Optional: Accessibility, Calendar, network (cloud AI or Harvest)
- Optional: Apple Intelligence enabled for on-device suggestions

---

## 🛠️ Build from source

```bash
git clone https://github.com/hoax3/Tally.git
cd Tally

./scripts/build-app.sh debug --open
```

Release-shaped local build:

```bash
./scripts/build-app.sh release --open
```

First launch runs the setup wizard: permissions → AI provider → workday.

### ✅ Tests

```bash
cd Packages/TallyCore && swift test
cd Apps/Tally && swift test
```

Optional live on-device Foundation Models check:

```bash
cd Packages/TallyCore
TALLY_LIVE_FM=1 swift test --filter liveCompleteWithRealisticFixture
```

### 📦 Install (v1.0)

| Method | Notes |
|--------|--------|
| 🐙 **GitHub Releases** | Signed + notarized DMG |
| 🍺 **Homebrew** | `brew install --cask tally` · `brew upgrade --cask tally` |
| 🛠️ **From source** | `./scripts/build-app.sh` |

| Script | Purpose |
|--------|---------|
| `scripts/build-app.sh` | Build `Apps/Tally/build/Tally.app` |
| `scripts/dist.sh` | Sign + notarize + DMG (Apple Developer env vars required) |
| `scripts/release.sh` | (v1) version bump → dist → GitHub Release |

---

## 🎮 Quick tour

1. **Menubar** — history, settings, manual log, sample/real check-in, export, morning brief
2. **Check-in card** — pick a suggestion, edit, skip, or allow auto-draft
3. **Settings** — ⚙️ General · 🗓️ Schedule · 🤖 AI · 🔗 Integrations · ℹ️ About
4. **Morning brief** — enable under Schedule

---

## 🏗️ Architecture

```
📦 Packages/TallyCore/
  🧩 TallyKit/            domain types
  💾 TallyStore/          GRDB + Keychain
  👀 ContextObservers/    apps, Accessibility, calendar
  🧠 SuggestionEngine/    LLM providers + prompts
  ⏰ Scheduler/           workday + check-in timing
  📤 ExportSinks/         Harvest mapping + sink protocol
  🧪 TallyTesting/        fixtures & mocks

🍎 Apps/Tally/            menubar app
  🎛️ Orchestrator/        check-in, catch-up, brief
  🌙 Notch/               cards & HUD
  🔗 Integrations/        Harvest + CSV UI
  …windows, history, wizard, menubar, state
```

- 📘 **What’s built:** [as-built reconciliation](docs/superpowers/2026-05-21-tally-as-built.md)
- 🎨 **Product intent:** [design spec](docs/superpowers/specs/2026-05-06-tally-design.md)
- 🗺️ **Plans:** [`docs/superpowers/plans/`](docs/superpowers/plans/)

When spec and code disagree, trust the as-built doc until the spec is revised.

---

## 🗺️ Roadmap

| Phase | Status |
|-------|--------|
| ✅ 1A–1D | Core app, scheduler, catch-up — done |
| ✅ 2 | Harvest export — done |
| ✅ 3A | Composable morning brief — done |
| 👉 **Next** | Polish ([Phase 1E](docs/superpowers/plans/2026-05-28-tally-phase1e-finish-1b1d.md)): icon, help, perf |
| 🚢 **v1.0** | Notarized DMG on GitHub Releases + Homebrew Cask, privacy policy |
| 🔮 **Later** | Toggl, Clio, optional Mac App Store |

---

## 🤝 Contributing

Issues and PRs are welcome.

1. 📖 Read the [as-built](docs/superpowers/2026-05-21-tally-as-built.md) before large changes
2. 🧩 Keep module boundaries (`TallyKit` has no I/O; UI stays in `Apps/Tally`)
3. ✅ Run `swift test` in both packages before opening a PR
4. 🔐 Don’t commit secrets (PATs, `.env`, signing certs)
5. 🔌 New export integrations should implement `TimeEntrySink`

Good starting points: Toggl/Clio sinks, empty-state copy, tests, Homebrew cask polish, docs.

---

## 🔐 Data locations

| Item | Location |
|------|----------|
| 🗄️ Database | `~/Library/Application Support/Tally/tally.sqlite` |
| ⚙️ Settings | UserDefaults |
| 🔑 API keys / Harvest PAT | Keychain |
| 🧹 Delete all data | Settings → About |

A full privacy policy will land under `docs/legal/` before the public v1 cut.

---

## ☕ Support

If Tally saves you billable time, you can [buy me a coffee](https://buymeacoffee.com/hoax3).

---

## 📜 License

[MIT](LICENSE) — Copyright © 2026 Justin Begley

Menubar icon: [Tally marks icons created by Rahul Kaklotar - Flaticon](https://www.flaticon.com/free-icons/tally-marks)
