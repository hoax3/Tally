<p align="center">
  <h1 align="center">⏱️ Tally</h1>
  <p align="center"><strong>Capture billable hours while the work is still warm.</strong></p>
  <p align="center">
    A friendly macOS menubar app that checks in once an hour,<br/>
    suggests what you just did, and gets out of your way.
  </p>
</p>

<p align="center">
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-22c55e?style=for-the-badge&logo=open-source-initiative&logoColor=white" />
  <img alt="Platform: macOS 26+" src="https://img.shields.io/badge/macOS-26%2B-0ea5e9?style=for-the-badge&logo=apple&logoColor=white" />
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-f97316?style=for-the-badge&logo=swift&logoColor=white" />
  <img alt="Status: pre-v1" src="https://img.shields.io/badge/status-pre--v1.0-a855f7?style=for-the-badge" />
  <img alt="PRs welcome" src="https://img.shields.io/badge/PRs-welcome-ec4899?style=for-the-badge&logo=github&logoColor=white" />
</p>

<p align="center">
  <a href="#-hey-friend">Welcome</a> ·
  <a href="#-what-tally-does">Features</a> ·
  <a href="#-run-it-on-your-mac">Build</a> ·
  <a href="#-privacy-first-always">Privacy</a> ·
  <a href="#-come-hang-out--contribute">Contribute</a>
</p>

---

## 👋 Hey, friend

Ever finish a day of deep work, open Harvest, and stare at a blank timesheet like:

> “Wait… what *was* I doing between 11 and 2?”

Yeah. Same. That’s the whole reason Tally exists.

**Tally lives in your menubar.** During your workday it pops a tiny card at the top of each hour with a few AI-suggested descriptions of what you just did — pulled from the apps you used, optional window titles, and your calendar. You tap one (or tweak it) in a few seconds. Done. Back to work.

No reconstructing your day from Slack archaeology at 5pm. No guilt. Just a gentle hourly nudge while the memory is still fresh.

> 🌱 **Open source · free forever · MIT licensed**  
> No freemium. No paywall. No “Pro.” Just a tool you can fork, hack, and ship.

---

## ✨ What Tally does

<table>
<tr>
<td width="50%" valign="top">

### 🔔 Hourly check-in
- Pops at the top of your hour (hourly / 30‑min / custom)
- Notch card on MacBooks · HUD pill everywhere else
- Suggestions from **Apple Intelligence**, Claude, OpenAI, Ollama, or LM Studio
- Prefetches so the card feels snappy
- Notices when you were away
- Soft auto-draft if you ignore it
- Catch-up after sleep for missed hours

</td>
<td width="50%" valign="top">

### 📅 Schedule & history
- Edit today’s entries anytime
- Lunch + quiet windows = peace
- Launch at login
- Missed-hour & sync badges on the menubar icon
- First-run wizard that doesn’t hate you

</td>
</tr>
<tr>
<td width="50%" valign="top">

### ☀️ Morning brief
Wake up to a composable little summary:
- 📆 Today’s agenda
- 📊 Yesterday in numbers
- 🎯 Suggested focus (LLM)

Toggle each block in **Settings → Schedule**. Build the brief *you* want.

</td>
<td width="50%" valign="top">

### 🚀 Export
- 🌾 **Harvest** — connect with a PAT, map projects/tasks, auto-push if you like
- 📄 **CSV** — no account needed
- 🔜 Toggl & Clio — post-v1 (PRs very welcome!)

</td>
</tr>
</table>

---

## 🛡️ Privacy first, always

Your hours are **yours**. Tally is built local-first on purpose.

| 🟢 Stays on your Mac | 🟡 Only if you opt in |
|---|---|
| SQLite database under Application Support | Window titles (Accessibility) |
| Settings + history | Calendar event titles |
| On-device Apple Intelligence / Ollama / LM Studio | Cloud LLMs (Claude / OpenAI) — **you** bring the API key |
| | Harvest sync (your PAT) |

👀 Settings → **AI → Privacy panel** shows the last thing we sent to a model. No mystery payloads.

🚫 Tally does **not** read files, browser page contents, messages, keystrokes, or your clipboard. Calendar attendees never go to an LLM.

---

## 🧰 What you’ll need

- 🍎 **macOS 26+** (Apple Intelligence / Foundation Models baseline)
- 🛠️ Xcode / **Swift 6.2** toolchain
- Optional: Accessibility, Calendar, network (for cloud AI or Harvest)
- Optional: Apple Intelligence turned on for free on-device suggestions

---

## 🚀 Run it on your Mac

```bash
git clone <this-repo-url>
cd billy-ng

# Build a real .app and open it 🎉
./scripts/build-app.sh debug --open
```

Want a release-shaped local build?

```bash
./scripts/build-app.sh release --open
```

First launch walks you through a short wizard: permissions → AI provider → workday. Then you’re off.

### ✅ Tests (we like green checkmarks)

```bash
cd Packages/TallyCore && swift test
cd Apps/Tally && swift test
```

Feeling adventurous? Hit a real on-device model:

```bash
cd Packages/TallyCore
TALLY_LIVE_FM=1 swift test --filter liveCompleteWithRealisticFixture
```

### 📦 Distribution scripts

| Script | What it does |
|--------|----------------|
| `scripts/build-app.sh` | Builds `Apps/Tally/build/Tally.app` |
| `scripts/dist.sh` | Sign + notarize + DMG (needs your Apple Developer env vars) |

> ⚠️ Auto-update via Sparkle is still a stub — we’re wiring that in [Phase 1E](docs/superpowers/plans/2026-05-28-tally-phase1e-finish-1b1d.md). Hang tight!

---

## 🎮 Quick tour

1. **Menubar icon** → history, settings, manual log, try a sample check-in, export, morning brief  
2. **Check-in card** → pick a suggestion, edit, skip, or let auto-draft catch it  
3. **Settings**  
   - ⚙️ **General** — login item, icon vibe, sounds, theme  
   - 🗓️ **Schedule** — workday, cadence, lunch, quiet hours, brief blocks  
   - 🤖 **AI** — provider, keys, context toggles, privacy panel  
   - 🔗 **Integrations** — Harvest  
   - ℹ️ **About** — version, data export / delete  
4. **Morning brief** — flip it on under Schedule and greet tomorrow like a pro  

---

## 🏗️ Peek under the hood

Friendly map of the SwiftPM layout:

```
📦 Packages/TallyCore/
  🧩 TallyKit/            domain types
  💾 TallyStore/          GRDB + Keychain
  👀 ContextObservers/    apps, Accessibility, calendar
  🧠 SuggestionEngine/    LLM providers + prompts
  ⏰ Scheduler/           workday + check-in timing
  📤 ExportSinks/         Harvest mapping + sink protocol
  🧪 TallyTesting/        fixtures & mocks

🍎 Apps/Tally/              the menubar app
  🎛️ Orchestrator/         check-in, catch-up, brief
  🌙 Notch/                 cards & HUD
  🔗 Integrations/          Harvest + CSV UI
  …windows, history, wizard, menubar, state
```

Want the deep dive?

- 📘 **What’s actually built:** [as-built reconciliation](docs/superpowers/2026-05-21-tally-as-built.md)  
- 🎨 **Product intent:** [design spec](docs/superpowers/specs/2026-05-06-tally-design.md)  
- 🗺️ **Plans:** [`docs/superpowers/plans/`](docs/superpowers/plans/)

> 💡 Spec and code sometimes disagree. Trust the **as-built** doc until we update the spec.

<details>
<summary>📚 Where should docs live? (spoiler: not a GitHub Wiki)</summary>

<br/>

We keep everything **in the repo** so docs ship with the code, show up in PRs, and don’t drift on a second git remote.

| | `docs/` in-repo ✅ | GitHub Wiki ❌ |
|---|---|---|
| Versioned with code | Yes | Separate repo |
| Reviewable in PRs | Yes | Awkward |
| Easy to find | Linked right here | Hidden tab |

`README` = front door · `docs/superpowers/` = the library · Wiki = we don’t use one.

</details>

---

## 🗺️ Roadmap (come along for the ride)

| Phase | Vibes |
|-------|--------|
| ✅ 1A–1D | Core app, scheduler, catch-up |
| ✅ 2 | Harvest export |
| ✅ 3A | Composable morning brief |
| 👉 **1E** | Real Sparkle, app icon, help, polish, perf pass |
| 🚢 **v1.0** | Notarized DMG, appcast, privacy policy, public launch |
| 🔮 Post-v1 | Toggl, Clio, maybe Mac App Store |

We almost went freemium. Then we opened the source instead. **Everything stays free.** 💚

---

## 🤝 Come hang out & contribute

You don’t need to be a Swift wizard. Issues, copy tweaks, tests, docs, new sinks — all loved.

**House rules (gentle ones):**

1. 📖 Skim the [as-built](docs/superpowers/2026-05-21-tally-as-built.md) so you don’t reinvent shipped work  
2. 🧩 Keep module boundaries happy (`TallyKit` has no I/O; UI lives in `Apps/Tally`)  
3. ✅ Run `swift test` in both packages before a PR  
4. 🔐 Never commit secrets (PATs, `.env`, certs)  
5. 🔌 New billing platforms → implement `TimeEntrySink`

**Fun starter ideas:** Toggl/Clio sinks · empty-state copy · more tests · Sparkle wiring · docs love

PRs welcome. Issues welcome. “I tried it and it was weird” reports *especially* welcome.

---

## 🔐 Your data, your Mac

| Thing | Where it lives |
|-------|----------------|
| 🗄️ Database | `~/Library/Application Support/Tally/tally.sqlite` |
| ⚙️ Settings | UserDefaults |
| 🔑 API keys / Harvest PAT | Keychain |
| 🧹 Nuclear option | Settings → About → delete data |

A full privacy policy will land in `docs/legal/` before the public v1 cut.

---

## 📜 License

**[MIT](LICENSE)** — Copyright © 2026 Justin Begley

Fork it. Remix it. Ship it in your company. Just keep the license notice around.

---

<p align="center">
  <strong>Thanks for stopping by. ✨</strong><br/>
  Go capture an hour. Future-you (and future-invoice) will high-five you.
</p>
