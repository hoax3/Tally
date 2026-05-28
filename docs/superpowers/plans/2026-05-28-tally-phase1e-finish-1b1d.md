# Tally Phase 1E — Close 1B/1D Foundational Debt

> **For agentic workers:** Tasks use checkbox (`- [ ]`) syntax for tracking. Each task is self-contained and ends with a build verification. STOP markers indicate external decisions (app icon, EdDSA key generation, GitHub repo URL) that an agent must ask the human about before proceeding.

**Goal:** Bring Tally to the "actually finished" state the original spec described. Several items in Phase 1B/1D shipped as stubs or were skipped:

- Sparkle self-update was deferred to a stub (`Update/README.md` says "not wired")
- `UpdaterController.checkForUpdates()` shows an "Updates not configured" alert
- The app may be running without a real `AppIcon.icns`
- No in-app help / "how Tally works" intro for new users
- Manual UI checklists from 1D and 3A still have unchecked items
- No performance/battery audit has been run

These aren't release-time tasks — they're foundational gaps. This plan closes them as a prerequisite for the v1 release plan. Phase 1E **gates** [the v1 release plan](2026-05-28-tally-v1-release.md).

**Tech stack:** Swift 6, Sparkle 2.x via SPM, SwiftUI, `Instruments` (profiling).

**Spec references:**
- [§3.2 Tech choices](../specs/2026-05-06-tally-design.md#32-tech-choices) — "Signed + notarized DMG distribution with Sparkle self-update"
- [§Distribution](../specs/2026-05-06-tally-design.md#distribution-and-deployment) — Sparkle was supposed to be done by Phase 1–2
- [§7 Settings — About](../specs/2026-05-06-tally-design.md#7-settings)
- [As-built v1 release scope](../2026-05-21-tally-as-built.md#v1-release-scope)

**Out of scope (push to v1 release plan):**
- Crash reporting (Sentry) — new infrastructure, not 1B/1D debt
- Public privacy policy doc — release-prep, not debt
- README / landing-page polish — release-prep
- `dist.sh` Sparkle extensions / `appcast.xml` / `release.sh` driver — release pipeline

**External prerequisites (block plan execution):**
- Sparkle's `generate_keys` tool (comes with the SPM dep — available after Task 1)
- App icon asset (Task 4 STOP)

---

## File structure summary

```
Apps/Tally/
├── Package.swift                                       (modify — Task 1)
├── Sources/Tally/
│   ├── Resources/
│   │   ├── Info.plist                                  (modify — Task 2)
│   │   └── AppIcon.icns                                (new — Task 4)
│   ├── Update/
│   │   ├── UpdaterController.swift                     (rewrite — Task 1)
│   │   └── README.md                                   (rewrite — Task 1)
│   ├── Windows/AboutTab.swift                          (modify — Task 3)
│   ├── Menubar/MenubarController.swift                 (modify — Task 3)
│   ├── AppDelegate.swift                               (modify — Tasks 1, 3)
│   ├── Wizard/FirstRunWizard.swift                     (modify — Task 5)
│   └── Help/                                           (new dir — Task 6)
│       └── HowTallyWorksView.swift                     (new — Task 6)
└── Tests/TallyAppTests/
    └── UpdaterControllerTests.swift                    (new — Task 1)

docs/superpowers/
├── plans/2026-05-28-tally-phase1e-finish-1b1d.md       (this file)
└── 2026-05-21-tally-as-built.md                        (update — Task 9)
```

---

## Milestone M1 — Sparkle real integration

### Task 1: Sparkle SPM + real `UpdaterController`

Replaces the 1D stub with a working Sparkle 2 integration. The feed URL stays as a placeholder until the v1 release plan defines `appcast/appcast.xml`; this task only needs Sparkle to **initialize cleanly** and not crash.

**Files:**
- Modify: `Apps/Tally/Package.swift`
- Rewrite: `Apps/Tally/Sources/Tally/Update/UpdaterController.swift`
- Rewrite: `Apps/Tally/Sources/Tally/Update/README.md`
- Modify: `Apps/Tally/Sources/Tally/AppDelegate.swift`
- Create: `Apps/Tally/Tests/TallyAppTests/UpdaterControllerTests.swift`

- [ ] **Step 1: Add Sparkle to Package.swift**

```swift
dependencies: [
    .package(path: "../../Packages/TallyCore"),
    .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0"),
],
targets: [
    .executableTarget(
        name: "Tally",
        dependencies: [
            // existing TallyCore products...
            .product(name: "Sparkle", package: "Sparkle"),
        ],
        // exclude / swiftLanguageModes unchanged
    ),
    // testTarget unchanged
],
```

- [ ] **Step 2: Replace the stub**

`Apps/Tally/Sources/Tally/Update/UpdaterController.swift`:

```swift
import AppKit
import Sparkle

/// Wraps `SPUStandardUpdaterController` so the rest of the app can trigger
/// update checks without importing Sparkle directly. The controller is
/// constructed at launch with `startingUpdater: true`, which schedules the
/// first background check after Sparkle's default interval (typically 24h
/// after launch) and respects `SUEnableAutomaticChecks` from Info.plist.
@MainActor
final class UpdaterController: NSObject {
    static let shared = UpdaterController()

    private let updater: SPUStandardUpdaterController

    private override init() {
        self.updater = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        super.init()
    }

    /// User-initiated "Check for updates…" from About / menubar.
    @objc func checkForUpdates(_ sender: Any?) {
        updater.checkForUpdates(sender)
    }
}
```

- [ ] **Step 3: Initialize at launch**

In `Apps/Tally/Sources/Tally/AppDelegate.swift`, near the top of `applicationDidFinishLaunching`:

```swift
_ = UpdaterController.shared  // schedules first background check
```

- [ ] **Step 4: Smoke test**

`Apps/Tally/Tests/TallyAppTests/UpdaterControllerTests.swift`:

```swift
import Testing
@testable import Tally

@Suite("UpdaterController")
@MainActor
struct UpdaterControllerTests {
    @Test("shared instance is reachable and a singleton")
    func sharedInstantiates() {
        let a = UpdaterController.shared
        let b = UpdaterController.shared
        #expect(a === b)
    }
}
```

Real "does the feed resolve?" verification is **manual** (Task 8) — it requires a real appcast (the v1 release plan ships that).

- [ ] **Step 5: Rewrite README into an operator runbook**

`Apps/Tally/Sources/Tally/Update/README.md`:

```markdown
# Tally — Sparkle self-update

Sparkle 2 is wired in (`UpdaterController.shared`). The actual feed URL +
EdDSA public key live in `Info.plist` and are populated by the v1 release
plan (see `plans/2026-05-28-tally-v1-release.md`).

## Generating EdDSA keys (one-time)

After `swift build` succeeds (so Sparkle is in `.build/checkouts`):

```bash
./Apps/Tally/.build/checkouts/Sparkle/bin/generate_keys
```

The printed public key goes into `Info.plist` as `SUPublicEDKey`. The
private key is stored in the dev's login Keychain at
`https://sparkle-project.org` — back it up to 1Password.

## Cutting a release

See `scripts/release.sh` (added in the v1 release plan).
```

- [ ] **Step 6: Build + test + commit**

```bash
cd Apps/Tally && swift build 2>&1 | tail -5
cd Apps/Tally && swift test --filter UpdaterController 2>&1 | tail -10
```

Both green.

```bash
git add Apps/Tally/Package.swift Apps/Tally/Package.resolved \
        Apps/Tally/Sources/Tally/Update/UpdaterController.swift \
        Apps/Tally/Sources/Tally/Update/README.md \
        Apps/Tally/Sources/Tally/AppDelegate.swift \
        Apps/Tally/Tests/TallyAppTests/UpdaterControllerTests.swift
git commit -m "feat(tally): wire real Sparkle 2 UpdaterController (closes 1D stub)"
```

---

### Task 2: Info.plist completion

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Resources/Info.plist`

- [ ] **Step 1: Generate EdDSA keys**

```bash
./Apps/Tally/.build/checkouts/Sparkle/bin/generate_keys
```

**STOP**: copy the printed public key into Info.plist (Step 2). The private key stays in Keychain — never commit it.

- [ ] **Step 2: Add Sparkle keys + verify version metadata**

```xml
<key>SUFeedURL</key>
<string>https://raw.githubusercontent.com/OWNER/REPO/main/appcast/appcast.xml</string>
<key>SUPublicEDKey</key>
<string>PASTE_PUBLIC_KEY_HERE</string>
<key>SUEnableAutomaticChecks</key>
<true/>
<key>SUScheduledCheckInterval</key>
<integer>86400</integer>
```

**STOP**: confirm with the human which GitHub `OWNER/REPO` the appcast will live at. Without this, installed users can't fetch updates.

Also verify the existing keys are sane:
- `CFBundleShortVersionString` should read `1.0.0` (or whatever the v1 target version is)
- `CFBundleVersion` matches (build number; `1` is fine)
- `CFBundleIconFile = AppIcon` (Task 4 will create the matching `.icns`)
- `LSMinimumSystemVersion = 14.0` (matches `Package.swift`'s `.macOS(.v26)` is fine for runtime; the actual minimum macOS we support is 14.0)

- [ ] **Step 3: Build + commit**

```bash
cd Apps/Tally && swift build 2>&1 | tail -3
git add Apps/Tally/Sources/Tally/Resources/Info.plist
git commit -m "feat(tally): Info.plist gains Sparkle feed URL + EdDSA pubkey"
```

---

## Milestone M2 — UI wiring & assets

### Task 3: About tab + menubar "Check for Updates…" wiring

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Windows/AboutTab.swift`
- Modify: `Apps/Tally/Sources/Tally/Menubar/MenubarController.swift`
- Modify: `Apps/Tally/Sources/Tally/AppDelegate.swift`

- [ ] **Step 1: About button calls the real updater**

In `AboutTab.swift`:

```swift
Button("Check for updates…") {
    UpdaterController.shared.checkForUpdates(nil)
}
```

- [ ] **Step 2: Add menubar item**

`MenubarController.swift`:

```swift
var onCheckForUpdates: (() -> Void)?

// in menu construction, between "Open History" and "Settings…":
let updates = NSMenuItem(title: "Check for Updates…", action: #selector(handleCheckUpdates), keyEquivalent: "")
updates.target = self
menu.addItem(updates)

@objc private func handleCheckUpdates() {
    onCheckForUpdates?()
}
```

- [ ] **Step 3: Wire in AppDelegate**

```swift
menubar?.onCheckForUpdates = { UpdaterController.shared.checkForUpdates(nil) }
```

- [ ] **Step 4: Build + commit**

```bash
cd Apps/Tally && swift build 2>&1 | tail -3
git add Apps/Tally/Sources/Tally/Windows/AboutTab.swift \
        Apps/Tally/Sources/Tally/Menubar/MenubarController.swift \
        Apps/Tally/Sources/Tally/AppDelegate.swift
git commit -m "feat(tally): About + menubar trigger real Sparkle update check"
```

---

### Task 4: App icon

**Files:**
- Create: `Apps/Tally/Sources/Tally/Resources/AppIcon.icns`
- Verify: `Info.plist` `CFBundleIconFile = AppIcon`

- [ ] **Step 1: Check what exists**

```bash
ls Apps/Tally/Sources/Tally/Resources/AppIcon.icns 2>/dev/null \
    && echo "icon present" \
    || echo "icon MISSING"
```

- [ ] **Step 2: Source or generate**

**STOP**: if the icon is missing, ask the human:

1. Do they have a designed icon? (preferred — drop the `.icns` in)
2. Or should we ship an interim glyph?

Acceptable interim: a Tally `T` glyph generated via `iconutil`:

```bash
# Create a 1024×1024 PNG via Preview / Figma / any tool, then:
mkdir AppIcon.iconset
sips -z 16 16     icon.png --out AppIcon.iconset/icon_16x16.png
sips -z 32 32     icon.png --out AppIcon.iconset/icon_16x16@2x.png
sips -z 32 32     icon.png --out AppIcon.iconset/icon_32x32.png
sips -z 64 64     icon.png --out AppIcon.iconset/icon_32x32@2x.png
sips -z 128 128   icon.png --out AppIcon.iconset/icon_128x128.png
sips -z 256 256   icon.png --out AppIcon.iconset/icon_128x128@2x.png
sips -z 256 256   icon.png --out AppIcon.iconset/icon_256x256.png
sips -z 512 512   icon.png --out AppIcon.iconset/icon_256x256@2x.png
sips -z 512 512   icon.png --out AppIcon.iconset/icon_512x512.png
cp icon.png AppIcon.iconset/icon_512x512@2x.png
iconutil -c icns AppIcon.iconset -o Apps/Tally/Sources/Tally/Resources/AppIcon.icns
```

Mark this as a follow-up if interim, so design knows it needs a final pass before v1.0.0 tag.

- [ ] **Step 3: Verify build picks up the icon**

```bash
./scripts/build-app.sh debug --open
```

The Dock / Cmd-Tab switcher should show the icon. Menubar item is fine either way (we use a monochrome glyph from SF Symbols there).

- [ ] **Step 4: Commit**

```bash
git add Apps/Tally/Sources/Tally/Resources/AppIcon.icns
git commit -m "feat(tally): add AppIcon.icns"
```

---

### Task 5: First-run wizard polish + empty-state copy audit

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Wizard/FirstRunWizard.swift`
- Modify (as needed): `Apps/Tally/Sources/Tally/Wizard/*.swift`
- Modify (as needed): empty-state views in `History/`, `Notch/`, `Windows/`

- [ ] **Step 1: First-run wizard walkthrough**

Run `./scripts/build-app.sh debug --open` against a **clean profile**:

```bash
rm -rf ~/Library/Application\ Support/Tally
rm ~/Library/Preferences/ai.tally.app.plist 2>/dev/null
./scripts/build-app.sh debug --open
```

Walk through every wizard step (`Welcome`, `Permissions`, `Provider`, `Workday`). For each step, note:

- Is the title clear?
- Is there one obvious next action?
- Does any step have placeholder copy or TODOs?
- Are accessibility/calendar permission prompts handled gracefully (allow, deny, skip)?

- [ ] **Step 2: Audit empty states**

Run the app with zero data. Check:

- **History view** with no entries → friendly message ("No tracked hours yet — Tally will start logging at your next workday's first check-in") rather than blank
- **Notch / HUD** when AI provider isn't configured → "Set up an AI provider in Settings → AI" instead of the suggestion area being blank
- **Integrations tab** before Harvest is connected → already polished from Phase 2
- **Settings → AI** when no providers are reachable → privacy panel still renders without crash

Anywhere copy is missing or unclear, fix in place.

- [ ] **Step 3: Audit copy for leftover phase references**

```bash
rg -i "phase ?\d|TODO|placeholder|stub|coming soon" Apps/Tally/Sources/Tally
```

Any user-visible result is a fix. Internal comments are fine.

- [ ] **Step 4: Build + commit**

Group polish edits into a single commit:

```bash
git add Apps/Tally/Sources/Tally
git commit -m "chore(tally): first-run wizard + empty-state copy polish"
```

If individual fixes are large enough to warrant their own commits (e.g. rewriting the Welcome step), split them.

---

### Task 6: In-app help — "How Tally works" intro + tooltips

Per §7 (Settings) and the spec's emphasis on local-first transparency, users need a quick orientation. v1 doesn't ship a help website; we put the intro in-app.

**Files:**
- Create: `Apps/Tally/Sources/Tally/Help/HowTallyWorksView.swift`
- Modify: `Apps/Tally/Sources/Tally/Windows/AboutTab.swift` (link)
- Modify: `Apps/Tally/Sources/Tally/Wizard/FirstRunWizard.swift` (final step links here)
- Modify (as needed): tooltips on Settings tabs

- [ ] **Step 1: Write the intro view**

`Apps/Tally/Sources/Tally/Help/HowTallyWorksView.swift`:

```swift
import SwiftUI

/// One-screen orientation: what Tally does, what it sees, where data
/// lives, how to disable any of it. Accessible from About → "How Tally
/// works" and as the final wizard step.
struct HowTallyWorksView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                section(
                    title: "What Tally does",
                    body: """
                    Every hour during your configured workday, Tally pops a small \
                    card down from the notch (or top center) and asks what you \
                    just worked on. It pre-fills suggestions based on the apps + \
                    calendar events from the last hour, you pick one or type your \
                    own, and the entry lands in History.
                    """
                )

                section(
                    title: "What it sees — and what it doesn't",
                    body: """
                    Tally observes: which app is frontmost, the active window \
                    title (only if you grant Accessibility), and calendar event \
                    titles (only if you grant Calendar). It never reads file \
                    contents, browser URLs, or message bodies.

                    Window titles and calendar event titles are sent to your \
                    chosen AI provider for suggestion drafting. Both are \
                    individually toggleable in Settings → AI.
                    """
                )

                section(
                    title: "Where data lives",
                    body: """
                    Everything stays on your Mac in \
                    ~/Library/Application Support/Tally/tally.sqlite. Suggestions \
                    from Apple's Foundation Models / Ollama / LM Studio run \
                    locally. Cloud providers (Claude, OpenAI) send the last \
                    hour's context to their respective APIs — Settings → AI's \
                    Privacy Panel always shows the most recent call.
                    """
                )

                section(
                    title: "Turning anything off",
                    body: """
                    • Skip a check-in: hit Esc or "Skip" on the card.
                    • Suppress hours: Settings → Schedule → quiet windows, lunch break.
                    • Disable AI entirely: Settings → AI → Provider → None.
                    • Stop window-title context: Settings → AI → uncheck "Include window titles."
                    • Delete all data: Settings → About → "Delete all data."
                    """
                )
            }
            .padding(24)
        }
        .frame(minWidth: 480, minHeight: 480)
    }

    private func section(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            Text(body)
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
```

- [ ] **Step 2: Link from About tab**

In `AboutTab.swift`, above the existing buttons:

```swift
NavigationLink("How Tally works") {
    HowTallyWorksView()
}
```

(If About isn't already inside a NavigationStack, present it as a sheet from a button instead.)

- [ ] **Step 3: Add as final wizard step**

In `FirstRunWizard.swift`, after the existing last step, add a "You're set up" step whose body is `HowTallyWorksView` (or a compressed version of it).

- [ ] **Step 4: Tooltips on key Settings controls**

SwiftUI's `.help(_:)` modifier — pass these:

- General → "Show menubar icon": "Hide if you prefer Tally to run silently."
- Schedule → "Custom interval": "Tally rounds to the nearest 5 minutes."
- AI → "Include calendar event titles": "Titles only — attendees are never sent."
- AI → "Include window titles": "Requires Accessibility permission. Useful for Slack, Figma, browser-based work."
- Integrations → Harvest "Auto-push on confirm": "Pushes immediately on confirmed check-in. Disable if you prefer batched exports."

Add `.help(...)` to each of those controls in their respective tab files.

- [ ] **Step 5: Build + commit**

```bash
cd Apps/Tally && swift build 2>&1 | tail -3
git add Apps/Tally/Sources/Tally/Help/HowTallyWorksView.swift \
        Apps/Tally/Sources/Tally/Windows/AboutTab.swift \
        Apps/Tally/Sources/Tally/Wizard/FirstRunWizard.swift \
        Apps/Tally/Sources/Tally/Windows/*Tab.swift
git commit -m "feat(tally): How-Tally-works intro view + Settings tooltips"
```

---

## Milestone M3 — Verification

### Task 7: Performance + battery audit

No fixes assumed up front — this is an evidence-gathering task. We capture three numbers and decide whether any are unacceptable.

**Targets** (informed by what's reasonable for a macOS menubar app):

- **Idle CPU**: <1% averaged over 5 minutes when no check-in is active and the active-app observer is running
- **Idle memory**: <100 MB resident
- **Per-check-in latency**: <300 ms from card-appear to suggestions-rendered when the provider is local

Anything significantly above target gets a follow-up task in this plan.

- [ ] **Step 1: Build release configuration**

```bash
./scripts/build-app.sh release
```

Profile against the release build (debug has heavy logging that distorts measurements).

- [ ] **Step 2: Idle CPU + memory baseline**

Launch the app, leave it idle for 5 minutes. Capture with `top`:

```bash
top -pid "$(pgrep -x Tally)" -l 30 -s 10 -stats pid,command,cpu,mem 2>&1 | tail -35
```

Record the median CPU% and resident-memory line. Append to a tracking file:

`docs/superpowers/perf-baselines.md` (create if missing):

```markdown
# Tally performance baselines

## 2026-05-28 — Phase 1E audit

| Metric | Value | Target | Status |
|---|---|---|---|
| Idle CPU (median over 5 min) | X% | <1% | OK / OVER |
| Idle resident memory | Y MB | <100 MB | OK / OVER |
| Per-check-in latency (local provider) | Z ms | <300 ms | OK / OVER |
| Battery impact (Activity Monitor → Energy) | "Low" / "Medium" / "High" | "Low" | OK / OVER |
```

- [ ] **Step 3: Per-check-in latency**

Trigger a real check-in (menubar → "Trigger Real Check-In"). Time from menubar click to suggestions visible. Three trials, record median.

- [ ] **Step 4: Battery impact**

Activity Monitor → Energy tab → look up Tally. "Energy Impact" column should read "Low" with the app idle.

- [ ] **Step 5: Triage**

For each metric over target, add a follow-up task here (Task 7a, 7b, …) describing the optimization to investigate. Common suspects:

- Active-app observer polling too aggressively → batch / debounce
- Ring buffer keeping too much history in memory → cap size or move to SQLite
- Calendar observer running EKEventStore queries on every snapshot → cache
- SwiftUI views recomputing on every settings change → narrow the bindings

- [ ] **Step 6: Commit baselines**

```bash
git add docs/superpowers/perf-baselines.md
git commit -m "chore(tally): record Phase 1E performance baselines"
```

If any optimizations were applied during triage, commit them separately as `perf(tally): …`.

---

### Task 8: Consolidated manual UI checklist

Execution, not editing. Closes the deferred items from prior plans plus 1E-specific checks.

- [ ] **Step 1: Pre-flight**

```bash
./scripts/build-app.sh debug --open
```

Opens cleanly with the new app icon visible.

- [ ] **Step 2: Carry-over from 1D plan** — every unchecked manual item in [the 1D plan's Task 14](2026-05-21-tally-phase1d-completion.md#task-14-manual-verification-checklist):

  - [ ] First-run wizard completes
  - [ ] Prefetch at :58, suggestions instant at :00
  - [ ] Idle hour detection → away UI
  - [ ] 30s auto-dismiss creates draft in History
  - [ ] About: reveal Finder, export/delete (test DB copy only)
  - [ ] Launch at login toggle works
  - [ ] Lunch + quiet window suppress check-in
  - [ ] Privacy panel after a real check-in
  - [ ] Integrations tab opens with no repeating Keychain prompts

- [ ] **Step 3: Carry-over from 3A plan** — [Task 9 of 3A](2026-05-27-tally-phase3a-morning-brief.md#task-9-manual-verification-checklist):

  - [ ] Schedule shows three block toggles when brief is enabled
  - [ ] Toggling each off hides the corresponding section in the brief
  - [ ] All three enabled: brief shows agenda, yesterday stats, focus bullets
  - [ ] Privacy panel reflects the focus-block call when focus is enabled
  - [ ] Workday-morning auto-fire includes today's agenda

- [ ] **Step 4: New 1E checks**

  - [ ] App icon shows in Dock / Cmd-Tab / Finder
  - [ ] About → "Check for updates" opens Sparkle UI (will say "you're up to date" — expected, no published feed yet)
  - [ ] Menubar → "Check for Updates…" does the same thing
  - [ ] About → "How Tally works" opens the orientation view; copy is readable end-to-end
  - [ ] First-run wizard's final step shows the orientation
  - [ ] Tooltips appear on hover in General / Schedule / AI / Integrations
  - [ ] Quitting and reopening doesn't re-prompt Keychain (regression watch from May-25 fix)
  - [ ] Clean profile (`rm -rf ~/Library/Application\ Support/Tally`) → wizard fires + completes

- [ ] **Step 5: Any failures become fixes**

Same-day commit if obvious; otherwise a follow-up task added here. **Do not tag 1E with known regressions.**

---

### Task 9: Tag `phase1e-complete`

- [ ] **Step 1: Update as-built**

Append to the changelog:

```markdown
| 2026-MM-DD | Phase 1E complete — Sparkle real integration (no more stub), App icon, About/menubar Check-for-Updates, first-run + empty-state polish, How-Tally-works intro, Settings tooltips, perf baselines recorded; manual UI checklists from 1D + 3A closed |
```

Update the queue:

```diff
- 6. **v1 release readiness** — [plan](plans/2026-05-28-tally-v1-release-readiness.md) (Sparkle SPM + EdDSA-signed appcast, full notarization, `release.sh` driver, manual checklist consolidation)
+ 6. ~~Phase 1E — close 1B/1D debt~~ — [plan](plans/2026-05-28-tally-phase1e-finish-1b1d.md) ✅ tagged `phase1e-complete`
+ 7. **v1 release** — [plan](plans/2026-05-28-tally-v1-release.md) (Sentry, privacy policy, README, dist + appcast + release.sh, cut v1.0.0)
```

- [ ] **Step 2: Tag**

```bash
git tag phase1e-complete
git log --oneline phase3a-morning-brief-complete..HEAD
```

The log should show roughly one commit per task.

---

## Suggested execution order

1. **Task 1** (Sparkle SPM + UpdaterController) — unblocks everything else
2. **Task 2** (Info.plist) — needs Sparkle in `.build/checkouts` for `generate_keys`; **STOP** for human input on EdDSA pubkey + repo URL
3. **Task 3** (About + menubar wiring) — depends on 1
4. **Task 4** (App icon) — independent; **STOP** for asset
5. **Task 5** (first-run + empty-state polish) — independent
6. **Task 6** (How-Tally-works + tooltips) — independent
7. **Task 7** (perf audit) — after 1–6 are merged so we're profiling the real shape
8. **Task 8** (manual UI checklist) — after everything is merged
9. **Task 9** (tag)

Tasks 4, 5, 6 are independent and can be parallelized in separate sessions.

---

## Self-review

**Scope discipline:** No item here is "new" feature work. Every task closes a stated or implied gap in 1B/1D. Sentry, privacy policy, README, dist/appcast/release.sh are all in the [v1 release plan](2026-05-28-tally-v1-release.md), not here.

**External-dependency gates:** Tasks 2 (EdDSA pubkey + repo URL) and 4 (app icon asset) are marked **STOP** so an executing agent halts and asks. Without those gates the agent would commit a fake placeholder or skip the icon entirely.

**Test-coverage realism:** The Sparkle UpdaterController smoke test only checks that the controller initializes. The full update flow is fundamentally manual to verify (Task 8 + the v1 release plan's smoke test). First-run wizard polish is also manual — UI tests for SwiftUI sheets aren't worth the maintenance burden for v1.

**Performance-audit candor:** Task 7 doesn't pretend to know what we'll find. The triage step explicitly says "for each metric over target, add a follow-up task." If everything passes, the perf-baselines doc still has value as a regression baseline for v1.1.

**Why "1E" not "1.5":** Numbering matches the existing phase tags (`phase1a-backend-complete`, `phase1b-app-ui-complete`, `phase1c-scheduler-integration-complete`, `phase1d-complete`). "Close debt from phase N" deserves its own letter so future readers don't think 1D shipped finished.

**What this plan deliberately doesn't include:**
- Localization (English-only is acceptable for v1)
- Crash reporting (v1 release plan; new infrastructure, not 1B/1D debt)
- "What's new" panel on auto-update (post-v1)
- Data restore beyond the existing About → Export (post-v1)
- A help website (v1 release plan covers README polish; full docs site is post-v1)
