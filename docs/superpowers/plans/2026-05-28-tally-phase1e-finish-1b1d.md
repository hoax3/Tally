# Tally Phase 1E — Close 1B/1D Foundational Debt

> **For agentic workers:** Tasks use checkbox (`- [ ]`) syntax for tracking. STOP markers need a human decision before proceeding.
>
> **Distribution (locked 2026-07-31):** Updates ship via **GitHub Releases + Homebrew Cask**. Sparkle in-app auto-update is **out of scope** (post-v1 optional). Do not add the Sparkle SPM dependency or an appcast.

**Goal:** Close foundational gaps left after 1B/1D so v1 can ship as a polished open-source app:

- “Check for updates” still shows a Sparkle stub alert — retarget to GitHub Releases
- App may lack a real `AppIcon.icns`
- No in-app “how Tally works” intro
- Manual UI checklists from 1D and 3A still open
- No performance / battery baseline recorded

Phase 1E **gates** [the v1 release plan](2026-05-28-tally-v1-release.md) (notarized DMG, `release.sh`, Homebrew Cask).

**Tech stack:** Swift 6, SwiftUI, Instruments (profiling).

**Out of scope:**
- Sparkle / appcast / EdDSA update signing
- Crash reporting (Sentry) — v1 plan
- Privacy policy, Homebrew Cask, `release.sh` — v1 plan

**External STOP:** App icon asset (Task 2) — ✅ shipped (`AppIcon.icns` from Tallyv2).

---

## Milestone M1 — Updates UX (no Sparkle)

### Task 1: Point “Check for updates” at GitHub Releases

**Files:**
- Rewrite: `Apps/Tally/Sources/Tally/Update/UpdaterController.swift`
- Rewrite: `Apps/Tally/Sources/Tally/Update/README.md`
- Modify: `Apps/Tally/Sources/Tally/Windows/AboutTab.swift`
- Modify (optional): `Apps/Tally/Sources/Tally/Menubar/MenubarController.swift`

- [x] **Step 1: Replace the stub**
- [x] **Step 2: Update `Update/README.md`**
- [x] **Step 3: Wire About (and optional menubar item)**
- [x] **Step 4: Build + commit**

---

## Milestone M2 — Polish

### Task 2: App icon

**Files:** `Apps/Tally/Sources/Tally/Resources/AppIcon.icns` + `Info.plist` `CFBundleIconFile`

- [x] **Step 1:** Check if `AppIcon.icns` exists
- [x] **Step 2:** **STOP** if missing — ask for a designed icon or generate an interim `T` glyph via `iconutil`
- [x] **Step 3:** `./scripts/build-app.sh debug --open` — Dock / Cmd-Tab shows the icon
- [x] **Step 4:** Commit

### Task 3: First-run wizard + empty-state copy

- [x] Clean profile walkthrough of the wizard (welcome → permissions → provider → workday)
- [x] Empty History / notch / AI states have friendly copy (no TODOs / phase jargon)
- [x] `rg -i "TODO|placeholder|stub|phase ?\d" Apps/Tally/Sources/Tally` — fix user-visible hits
- [x] Commit polish

### Task 4: “How Tally works” + Settings tooltips

- [x] Add `Help/HowTallyWorksView.swift` (what it does / what it sees / where data lives / how to turn things off)
- [x] Link from About + final wizard step
- [x] `.help(...)` on key General / Schedule / AI / Integrations controls
- [x] Build + commit

---

## Milestone M3 — Verification

### Task 5: Performance + battery audit

Targets (release build, idle 5 min):

| Metric | Target |
|--------|--------|
| Idle CPU | &lt;1% median |
| Idle RSS | &lt;100 MB |
| Check-in → suggestions (local LLM) | &lt;300 ms median |
| Energy Impact (idle) | Low |

- [x] Record results in `docs/superpowers/perf-baselines.md` (launch+settle sample; Instruments follow-ups noted)
- [x] Over-target metrics → follow-up tasks or same-day `perf(tally):` fixes
- [x] Commit baselines

### Task 6: Manual UI checklist

- [ ] `./scripts/build-app.sh debug --open`
- [ ] Carry-over unchecked items from [1D Task 14](2026-05-21-tally-phase1d-completion.md) and [3A Task 9](2026-05-27-tally-phase3a-morning-brief.md)
- [ ] About / menubar “updates” opens GitHub Releases (or shows a clear link)
- [ ] How Tally works + tooltips work
- [ ] Clean profile → wizard completes
- [ ] No repeating Keychain prompts on Integrations
- [ ] Fix regressions before tagging

### Task 7: Tag `phase1e-complete`

- [ ] Update as-built changelog + queue
- [ ] `git tag phase1e-complete`

---

## Suggested order

1 → 2 (STOP icon) → 3 → 4 (parallelizable) → 5 → 6 → 7

---

## Self-review

**Sparkle removed on purpose.** Open-source distribution is Releases + Homebrew; in-app Sparkle adds keys, appcast, and ongoing signing for little gain when `brew upgrade` covers power users.

**1E stays polish + debt**, not the release pipeline. Notarization, `release.sh`, and the Homebrew Cask live in the v1 plan.
