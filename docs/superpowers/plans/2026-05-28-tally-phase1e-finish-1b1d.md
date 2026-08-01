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

**External STOP:** App icon asset (Task 2).

---

## Milestone M1 — Updates UX (no Sparkle)

### Task 1: Point “Check for updates” at GitHub Releases

**Files:**
- Rewrite: `Apps/Tally/Sources/Tally/Update/UpdaterController.swift`
- Rewrite: `Apps/Tally/Sources/Tally/Update/README.md`
- Modify: `Apps/Tally/Sources/Tally/Windows/AboutTab.swift`
- Modify (optional): `Apps/Tally/Sources/Tally/Menubar/MenubarController.swift`

- [ ] **Step 1: Replace the stub**

`UpdaterController` opens the repo’s Releases page (and mentions Homebrew in the alert/copy):

```swift
import AppKit

enum UpdaterController {
    /// Public releases page — STOP: set real OWNER/REPO when the repo is public.
    static let releasesURL = URL(string: "https://github.com/OWNER/REPO/releases")!

    static func checkForUpdates() {
        NSWorkspace.shared.open(releasesURL)
    }
}
```

About button label can stay “Check for updates…” or become “View releases on GitHub…”. Prefer the latter if it reduces confusion with in-app auto-update.

- [ ] **Step 2: Update `Update/README.md`**

Document: distribution = GitHub Releases + `brew upgrade --cask tally` (once the cask lands). Sparkle is intentionally not used for v1.

- [ ] **Step 3: Wire About (and optional menubar item)**

Call `UpdaterController.checkForUpdates()` from About. Optional: menubar “View releases…”.

- [ ] **Step 4: Build + commit**

```bash
cd Apps/Tally && swift build 2>&1 | tail -5
git add Apps/Tally/Sources/Tally/Update Apps/Tally/Sources/Tally/Windows/AboutTab.swift \
        Apps/Tally/Sources/Tally/Menubar/MenubarController.swift
git commit -m "feat(tally): Check for updates opens GitHub Releases (no Sparkle)"
```

---

## Milestone M2 — Polish

### Task 2: App icon

**Files:** `Apps/Tally/Sources/Tally/Resources/AppIcon.icns` + `Info.plist` `CFBundleIconFile`

- [ ] **Step 1:** Check if `AppIcon.icns` exists
- [ ] **Step 2:** **STOP** if missing — ask for a designed icon or generate an interim `T` glyph via `iconutil`
- [ ] **Step 3:** `./scripts/build-app.sh debug --open` — Dock / Cmd-Tab shows the icon
- [ ] **Step 4:** Commit

### Task 3: First-run wizard + empty-state copy

- [ ] Clean profile walkthrough of the wizard (welcome → permissions → provider → workday)
- [ ] Empty History / notch / AI states have friendly copy (no TODOs / phase jargon)
- [ ] `rg -i "TODO|placeholder|stub|phase ?\d" Apps/Tally/Sources/Tally` — fix user-visible hits
- [ ] Commit polish

### Task 4: “How Tally works” + Settings tooltips

- [ ] Add `Help/HowTallyWorksView.swift` (what it does / what it sees / where data lives / how to turn things off)
- [ ] Link from About + final wizard step
- [ ] `.help(...)` on key General / Schedule / AI / Integrations controls
- [ ] Build + commit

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

- [ ] Record results in `docs/superpowers/perf-baselines.md`
- [ ] Over-target metrics → follow-up tasks or same-day `perf(tally):` fixes
- [ ] Commit baselines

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
