# Tally v1 — Release Readiness Implementation Plan

> **For agentic workers:** Tasks use checkbox (`- [ ]`) syntax for tracking. Each task is self-contained and ends with a build verification. Tasks that need external decisions (Apple Developer account, GitHub repo URL, app icon) flag them explicitly so an executing agent can stop and ask.

**Goal:** Ship Tally v1.0.0 as a signed + notarized + Sparkle-updatable DMG, distributed via GitHub Releases. After this plan completes, `./scripts/release.sh 1.0.0` should produce a downloadable DMG and update the appcast in one command, and existing installs should silently pick up future releases.

**Architecture:** Sparkle 2 via Swift Package Manager. Updates signed with EdDSA. Appcast hosted in-repo (`appcast/appcast.xml` served via `raw.githubusercontent.com`). DMG assets attached to GitHub Releases. Notarization via Apple's `notarytool` (already wired in `scripts/dist.sh`).

**Tech stack:** Swift 6, Sparkle 2.x via SPM, GitHub Releases, Apple `notarytool` / `codesign` / `stapler`.

**Scope decisions (locked):**
- Harvest is the **only** integration in v1. Toggl + Clio deferred (see [as-built](../2026-05-21-tally-as-built.md#v1-release-scope)).
- DMG + Sparkle distribution. **Mac App Store deferred post-v1.**
- Real Sparkle integration — not a stub, not deferred. Menubar apps live and die by silent auto-update.
- EdDSA update signing (the only option in modern Sparkle anyway).
- No delta updates in v1 — Tally's binary is small enough that full-DMG updates are fine.

**Spec references:**
- [§3.2 Tech choices](../specs/2026-05-06-tally-design.md#32-tech-choices) — "Signed + notarized DMG distribution with Sparkle self-update"
- [§Distribution](../specs/2026-05-06-tally-design.md#distribution-and-deployment) — DMG/Sparkle until Phase 3
- [As-built v1 release scope](../2026-05-21-tally-as-built.md#v1-release-scope)

**Out of scope (post-v1):**
- Toggl + Clio sinks (the protocol exists; they're a fill-in-the-blank later)
- Mac App Store target + sandboxing audit
- Delta updates / dedicated CDN
- Crash reporting / telemetry (no spec requirement; user privacy posture is local-first)
- Marketing site (separate effort; this plan covers product readiness, not GTM)

**External prerequisites (block plan execution if missing):**
- Paid Apple Developer Program membership ($99/yr)
- Developer ID Application certificate installed in login Keychain
- App-specific password generated at appleid.apple.com
- GitHub repository with Releases enabled (assumed: this repo's eventual public mirror)
- `Sparkle` CLI tools (`sign_update`, `generate_keys`) — comes from the Sparkle Xcode artifact

---

## File structure summary

```
Apps/Tally/
├── Package.swift                                       (modify — Task 1: add Sparkle dep)
├── Sources/Tally/
│   ├── Resources/
│   │   ├── Info.plist                                  (modify — Task 3: Sparkle keys)
│   │   ├── Tally.entitlements                          (verify — Task 3: hardened-runtime exceptions)
│   │   └── AppIcon.icns                                (new if missing — Task 7)
│   ├── Update/
│   │   ├── UpdaterController.swift                     (rewrite — Task 2)
│   │   └── README.md                                   (rewrite — Task 2; becomes operator runbook)
│   └── Windows/AboutTab.swift                          (modify — Task 4: menu wiring)
└── Tests/TallyAppTests/
    └── UpdaterControllerTests.swift                    (new — Task 2 smoke test)

appcast/
├── appcast.xml                                         (new — Task 6)
└── README.md                                           (new — Task 6: how the feed works)

scripts/
├── dist.sh                                             (modify — Task 5: sign_update + appcast)
└── release.sh                                          (new — Task 9: one-shot release driver)

docs/superpowers/
├── plans/2026-05-28-tally-v1-release-readiness.md     (this file)
└── 2026-05-21-tally-as-built.md                        (update — Task 10)
```

---

## Milestone M1 — Sparkle integration

### Task 1: Add Sparkle as an SPM dependency

**Files:**
- Modify: `Apps/Tally/Package.swift`

- [ ] **Step 1: Pin Sparkle**

Use a version pin (not a branch) so reproducible builds work in CI. Sparkle 2 is the current major.

```swift
// Apps/Tally/Package.swift
dependencies: [
    .package(path: "../../Packages/TallyCore"),
    .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0"),
],
targets: [
    .executableTarget(
        name: "Tally",
        dependencies: [
            // … existing TallyCore products …
            .product(name: "Sparkle", package: "Sparkle"),
        ],
        // … exclude, swiftLanguageModes unchanged …
    ),
    // testTarget unchanged
],
```

- [ ] **Step 2: Resolve + build**

```bash
cd Apps/Tally && swift build 2>&1 | tail -5
```

Expected: `Build complete!` with Sparkle pulled into `.build/checkouts/Sparkle`.

- [ ] **Step 3: Commit**

```bash
git add Apps/Tally/Package.swift Apps/Tally/Package.resolved
git commit -m "feat(tally): add Sparkle 2.6+ SPM dependency"
```

---

### Task 2: Real `UpdaterController` + smoke test

**Files:**
- Rewrite: `Apps/Tally/Sources/Tally/Update/UpdaterController.swift`
- Rewrite: `Apps/Tally/Sources/Tally/Update/README.md`
- Create: `Apps/Tally/Tests/TallyAppTests/UpdaterControllerTests.swift`

- [ ] **Step 1: Replace the stub**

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
        // delegate stays nil for v1 — we don't need to customize the feed
        // URL dynamically or filter releases per host. Revisit if we ship
        // staged rollouts.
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

    /// Exposed for tests: did `SPUStandardUpdaterController` initialize without
    /// crashing? The real check (does the feed actually resolve?) happens in
    /// production when the user clicks the menu item.
    var isStarted: Bool { updater.updater.sessionInProgress == false || updater.updater.sessionInProgress }
}
```

- [ ] **Step 2: Wire at launch**

In `Apps/Tally/Sources/Tally/AppDelegate.swift`, near the top of `applicationDidFinishLaunching`, add:

```swift
// Sparkle updater — initialize early so its first-launch check schedules
// itself. The controller is a singleton; subsequent accesses (About tab,
// menubar item) hit the same instance.
_ = UpdaterController.shared
```

- [ ] **Step 3: Rewrite the README into an operator runbook**

`Apps/Tally/Sources/Tally/Update/README.md`:

```markdown
# Tally — Sparkle self-update

Sparkle 2 is wired in (`UpdaterController`). This document is the runbook
for the developer cutting releases.

## Required signing artifacts

1. **EdDSA keys** (generated once, stored offline):

   ```bash
   .build/checkouts/Sparkle/bin/generate_keys
   ```

   This prints a public key — copy it into `Info.plist` as `SUPublicEDKey`.
   The matching private key lives in your login Keychain under
   `https://sparkle-project.org`. Back it up to 1Password.

2. **Appcast URL** in `Info.plist`:

   ```xml
   <key>SUFeedURL</key>
   <string>https://raw.githubusercontent.com/<owner>/<repo>/main/appcast/appcast.xml</string>
   ```

## Cutting a release

Use `./scripts/release.sh 1.x.y` — it bumps the version, signs the DMG,
signs the appcast entry, and pushes the GitHub Release. See
`scripts/release.sh` for env vars.

## Verifying updates work

1. Install v1.x.y from a freshly downloaded DMG.
2. Cut v1.x.(y+1) via `release.sh`.
3. Open the v1.x.y app. About → Check for updates should detect v1.x.(y+1)
   and offer to install. Background checks fire after Sparkle's default
   24h interval — manual trigger short-circuits that for testing.
```

- [ ] **Step 4: Smoke test**

`Apps/Tally/Tests/TallyAppTests/UpdaterControllerTests.swift`:

```swift
import Testing
@testable import Tally

@Suite("UpdaterController")
@MainActor
struct UpdaterControllerTests {
    @Test("shared instance is non-nil and reachable")
    func sharedInstantiates() {
        let controller = UpdaterController.shared
        #expect(controller === UpdaterController.shared)
    }
}
```

The deeper "does the appcast actually resolve" check is intentionally
**manual** — it requires the real Info.plist + a published appcast and
can't be exercised cleanly from a unit test.

- [ ] **Step 5: Run + commit**

```bash
cd Apps/Tally && swift test --filter UpdaterController 2>&1 | tail -10
```

Expected: 1 test passes. App builds, smoke test green.

```bash
git add Apps/Tally/Sources/Tally/Update/UpdaterController.swift \
        Apps/Tally/Sources/Tally/Update/README.md \
        Apps/Tally/Sources/Tally/AppDelegate.swift \
        Apps/Tally/Tests/TallyAppTests/UpdaterControllerTests.swift
git commit -m "feat(tally): wire SPUStandardUpdaterController into AppDelegate"
```

---

### Task 3: Info.plist + entitlements for Sparkle

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Resources/Info.plist`
- Verify: `Apps/Tally/Sources/Tally/Resources/Tally.entitlements`

- [ ] **Step 1: Generate EdDSA keys** (one-time, before any release)

```bash
# After Task 1 succeeded so Sparkle is in .build/checkouts
./Apps/Tally/.build/checkouts/Sparkle/bin/generate_keys
```

**STOP**: copy the printed public key into `Info.plist` (Step 2). The
private key is stored in the dev's login Keychain — do not commit it.

- [ ] **Step 2: Add Sparkle keys to Info.plist**

```xml
<key>SUFeedURL</key>
<string>https://raw.githubusercontent.com/OWNER/REPO/main/appcast/appcast.xml</string>
<key>SUPublicEDKey</key>
<string>PASTE_PUBLIC_KEY_FROM_GENERATE_KEYS</string>
<key>SUEnableAutomaticChecks</key>
<true/>
<key>SUScheduledCheckInterval</key>
<integer>86400</integer>
```

**STOP**: confirm with the human which GitHub `OWNER/REPO` the appcast
will live at. If the repo isn't public yet, the appcast URL won't resolve
for installed users — this is a release blocker.

- [ ] **Step 3: Verify entitlements stay compatible**

Sparkle 2 with `SPUStandardUpdaterController` works out of the box with
the hardened runtime as long as the app is **not** sandboxed and uses the
"Installer Launcher" XPC service that Sparkle ships. Check
`Tally.entitlements` for:

- `com.apple.security.app-sandbox` should be **false or absent** (we're not MAS-bound)
- `com.apple.security.cs.allow-jit` and `com.apple.security.cs.disable-library-validation` should be absent (Sparkle doesn't need them)

If `app-sandbox` is set to true, remove it — sandboxed Sparkle is a
post-v1 problem (gated on MAS).

- [ ] **Step 4: Build + commit**

```bash
cd Apps/Tally && swift build 2>&1 | tail -3
```

```bash
git add Apps/Tally/Sources/Tally/Resources/Info.plist
# (entitlements only commit if you actually had to change it)
git commit -m "feat(tally): Info.plist gains Sparkle feed URL + EdDSA pubkey"
```

---

## Milestone M2 — UI wiring

### Task 4: About tab + menubar "Check for updates"

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Windows/AboutTab.swift`
- Modify: `Apps/Tally/Sources/Tally/Menubar/MenubarController.swift`
- Modify: `Apps/Tally/Sources/Tally/AppDelegate.swift`

- [ ] **Step 1: About tab button calls the real updater**

In `AboutTab.swift`, replace the existing call site:

```swift
Button("Check for updates…") {
    UpdaterController.shared.checkForUpdates(nil)
}
```

- [ ] **Step 2: Add a menubar item**

`MenubarController.swift` — add a closure and menu entry:

```swift
var onCheckForUpdates: (() -> Void)?

// inside menu construction, near "Open History":
menu.addItem(
    NSMenuItem(title: "Check for Updates…", action: #selector(handleCheckUpdates), keyEquivalent: "")
)
```

Add the matching `@objc func handleCheckUpdates() { onCheckForUpdates?() }`.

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
git commit -m "feat(tally): About tab + menubar trigger Sparkle update check"
```

---

## Milestone M3 — Release pipeline

### Task 5: Extend `dist.sh` to sign + emit appcast entry

**Files:**
- Modify: `scripts/dist.sh`

- [ ] **Step 1: Add EdDSA signing of the DMG**

After the `hdiutil create` step, add:

```bash
echo "→ sign appcast entry"
SIGN_TOOL="$APP_PACKAGE/.build/checkouts/Sparkle/bin/sign_update"
if [ ! -x "$SIGN_TOOL" ]; then
  echo "error: $SIGN_TOOL not found. Run 'swift build' inside Apps/Tally first."
  exit 1
fi

SIG_BLOB="$("$SIGN_TOOL" "$DMG_PATH")"
SIG_LENGTH="$(stat -f%z "$DMG_PATH")"
echo "$SIG_BLOB" > "$BUILD_DIR/Tally.appcast.fragment"
echo "  → wrote signature fragment to $BUILD_DIR/Tally.appcast.fragment"
echo "  → DMG length: $SIG_LENGTH bytes"
```

`sign_update` prints something like `sparkle:edSignature="…" length="…"` —
that's the fragment we inject into `appcast.xml` in Task 9 (the `release.sh`
script consumes it).

- [ ] **Step 2: Smoke test (no commit)**

Confirm the script still runs end-to-end when env vars are set. If you
don't have signing creds available, dry-run by stubbing `codesign` and
`notarytool` — verify the new section parses without bash errors:

```bash
bash -n scripts/dist.sh && echo "syntax OK"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/dist.sh
git commit -m "feat(dist): dist.sh emits Sparkle appcast signature fragment"
```

---

### Task 6: Host the appcast in-repo

**Files:**
- Create: `appcast/appcast.xml`
- Create: `appcast/README.md`

- [ ] **Step 1: Bootstrap an empty appcast**

`appcast/appcast.xml`:

```xml
<?xml version="1.0" standalone="yes"?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"
     xmlns:dc="http://purl.org/dc/elements/1.1/"
     version="2.0">
  <channel>
    <title>Tally</title>
    <description>Tally update feed</description>
    <language>en</language>
    <!-- Releases appended by scripts/release.sh -->
  </channel>
</rss>
```

- [ ] **Step 2: Document the contract**

`appcast/README.md`:

```markdown
# Tally appcast

Sparkle feed served at `https://raw.githubusercontent.com/<owner>/<repo>/main/appcast/appcast.xml`.

## How releases land here

`scripts/release.sh vX.Y.Z` appends an `<item>` element pointing at the
DMG attached to the matching GitHub Release. Signatures come from
`sign_update` (run inside `dist.sh`). Both the signature **and** the
length are required — Sparkle rejects mismatches.

## Manual editing

Don't. Use `release.sh`. If you must fix a broken entry, edit, commit,
push to `main` — `raw.githubusercontent.com` serves directly from
`main` so changes are live within a minute.
```

- [ ] **Step 3: Commit**

```bash
git add appcast/appcast.xml appcast/README.md
git commit -m "feat(release): bootstrap empty Sparkle appcast feed"
```

---

### Task 7: First-launch polish (version + icon + About copy)

**Files:**
- Verify/modify: `Apps/Tally/Sources/Tally/Resources/Info.plist`
- Possibly create: `Apps/Tally/Sources/Tally/Resources/AppIcon.icns`
- Modify: `Apps/Tally/Sources/Tally/Windows/AboutTab.swift`

- [ ] **Step 1: Confirm version string**

Open `Info.plist`. `CFBundleShortVersionString` should be `1.0.0` and
`CFBundleVersion` should be `1` (or build number). Sparkle uses the
shortVersionString for user-visible comparison.

- [ ] **Step 2: Verify app icon**

Check `Apps/Tally/Sources/Tally/Resources/` for `AppIcon.icns` and that
`Info.plist` has `CFBundleIconFile = AppIcon`. If missing:

**STOP** and ask the human to provide an icon. v1 shipping without an
app icon looks unfinished. Acceptable interim: a temporary `T` glyph
icon generated via `iconutil`; flag it for design replacement before
v1.0.0 tag.

- [ ] **Step 3: About copy review**

In `AboutTab.swift`, confirm copy doesn't reference internal phases or
TODOs. The user-visible text should be:

- App name, version
- "Check for updates…" button
- "View on GitHub" / "Send feedback" / etc. — actual public surfaces only

If the About tab still has any "(Phase X)" / "stub" / placeholder
strings, scrub them.

- [ ] **Step 4: Commit**

Combined commit because these are tiny audit fixes:

```bash
git add -p Apps/Tally/Sources/Tally
git commit -m "chore(tally): v1 polish — version string, icon, About copy"
```

---

### Task 8: Consolidated manual UI checklist

This task is **execution, not editing.** Run through everything that's been
checkbox-deferred from prior plans plus new release-specific checks.
Mark each item as you verify.

**Files referenced (do not edit):**
- [1D checklist](2026-05-21-tally-phase1d-completion.md#task-14-manual-verification-checklist)
- [3A checklist](2026-05-27-tally-phase3a-morning-brief.md#task-9-manual-verification-checklist)

- [ ] **Step 1: Pre-flight build**

```bash
./scripts/build-app.sh debug --open
```

The app opens cleanly with the menubar icon visible.

- [ ] **Step 2: 1D manual items** — work through every unchecked manual
  item in the 1D plan (first-run wizard, prefetch at :58, idle hour, 30s
  auto-dismiss, About export/delete, launch at login, lunch/quiet
  windows, privacy panel, **no repeating Keychain prompts on Integrations
  tab**).

- [ ] **Step 3: 3A manual items** — Schedule shows three block toggles,
  toggling hides corresponding sections, focus block appears when LLM is
  reachable, privacy panel shows the focus prompt.

- [ ] **Step 4: Release-specific new checks**

  - [ ] `About → Check for updates` opens Sparkle UI (will say "you're on
    the latest version" since the appcast is empty — that's expected)
  - [ ] Menubar `Check for Updates…` does the same thing
  - [ ] Quitting the app and reopening doesn't re-prompt for Keychain
    access (regression watch from the May-25 fix)
  - [ ] The first launch on a fresh user (delete `~/Library/Application
    Support/Tally`) walks through the wizard cleanly
  - [ ] Code signing identity reads as the Developer ID (not `Tally Dev`)
    when built via `./scripts/dist.sh`:
    ```bash
    codesign -dv --verbose=4 Apps/Tally/build/Tally.app 2>&1 | grep Authority
    ```

- [ ] **Step 5: File any regressions as new tasks**

Anything broken gets either a same-day fix commit (if obvious) or a
follow-up task added below this one in the plan. Do not tag v1.0.0 with
known regressions.

---

### Task 9: One-shot `release.sh`

**Files:**
- Create: `scripts/release.sh`

- [ ] **Step 1: Write the driver**

```bash
#!/usr/bin/env bash
# Cut a Tally release: bump version, run dist.sh, append to appcast,
# create GitHub Release with DMG attached.
#
# Usage: ./scripts/release.sh 1.0.0
#
# Required env vars (same as dist.sh) + GH_TOKEN if `gh` isn't already
# authenticated.

set -euo pipefail

if [ -z "${1:-}" ]; then
  echo "usage: $0 <version>"
  exit 1
fi

VERSION="$1"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLIST="$REPO_ROOT/Apps/Tally/Sources/Tally/Resources/Info.plist"
APPCAST="$REPO_ROOT/appcast/appcast.xml"
BUILD_DIR="$REPO_ROOT/Apps/Tally/build"
DMG="$BUILD_DIR/Tally.dmg"

echo "→ bump CFBundleShortVersionString to $VERSION"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"

git add "$PLIST"
git commit -m "chore(release): bump to $VERSION" || true  # noop if already bumped

echo "→ dist.sh (build, sign, notarize, dmg, sign_update)"
"$REPO_ROOT/scripts/dist.sh"

if [ ! -f "$BUILD_DIR/Tally.appcast.fragment" ]; then
  echo "error: dist.sh did not produce Tally.appcast.fragment"
  exit 1
fi

SIG_FRAGMENT="$(cat "$BUILD_DIR/Tally.appcast.fragment")"
DMG_URL="https://github.com/OWNER/REPO/releases/download/v$VERSION/Tally-$VERSION.dmg"
PUB_DATE="$(date -u +"%a, %d %b %Y %H:%M:%S +0000")"

echo "→ append <item> to appcast"
ITEM=$(cat <<EOF
    <item>
      <title>Tally $VERSION</title>
      <pubDate>$PUB_DATE</pubDate>
      <sparkle:version>$VERSION</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
      <enclosure url="$DMG_URL" $SIG_FRAGMENT type="application/octet-stream"/>
    </item>
EOF
)
# Insert before </channel>
awk -v item="$ITEM" '/<\/channel>/ { print item } { print }' "$APPCAST" > "$APPCAST.tmp"
mv "$APPCAST.tmp" "$APPCAST"

git add "$APPCAST"
git commit -m "release: appcast entry for $VERSION"

echo "→ tag + push"
git tag "v$VERSION"
git push origin HEAD --tags

echo "→ create GitHub Release"
gh release create "v$VERSION" "$DMG#Tally-$VERSION.dmg" \
  --title "Tally $VERSION" \
  --notes "See appcast.xml for details."

echo "done: v$VERSION shipped"
```

**STOP**: confirm `OWNER/REPO` placeholder before running. Also confirm
the human is OK with `git push origin HEAD --tags` running unattended
(this plan assumes yes; if not, split that out).

- [ ] **Step 2: Mark executable**

```bash
chmod +x scripts/release.sh
```

- [ ] **Step 3: Dry-run lint**

```bash
bash -n scripts/release.sh && echo "syntax OK"
```

- [ ] **Step 4: Commit**

```bash
git add scripts/release.sh
git commit -m "feat(release): one-shot release.sh driver (version + dist + appcast + gh)"
```

---

### Task 10: Update as-built + tag v1.0.0

**Files:**
- Modify: `docs/superpowers/2026-05-21-tally-as-built.md`

- [ ] **Step 1: Flip the Sparkle row in the matrix**

```diff
- | Signed DMG + Sparkle | 1 | 1C Task 6 / 1D ✅ | `build-app.sh` + `scripts/dist.sh`; Sparkle stub only |
+ | Signed DMG + Sparkle | 1 | 1C Task 6 / 1D / v1 release ✅ | Done — Sparkle 2 wired, EdDSA-signed appcast at `appcast/appcast.xml`; tag `v1.0.0` |
```

- [ ] **Step 2: Strike the v1-release-readiness row from the queue**

```diff
- 6. **v1 release readiness** — Sparkle wiring (currently a stub), notarization, dist polish, final UX pass (plan TBD)
+ 6. ~~v1 release readiness~~ — [plan](plans/2026-05-28-tally-v1-release-readiness.md) ✅ tagged `v1.0.0`
```

- [ ] **Step 3: Append changelog**

```diff
+ | 2026-MM-DD | v1.0.0 released: Sparkle self-update wired, signed + notarized DMG via GitHub Releases, appcast in-repo. Toggl/Clio + MAS remain post-v1 |
```

- [ ] **Step 4: Run the release**

```bash
./scripts/release.sh 1.0.0
```

This is the actual release moment. After it succeeds:

```bash
git add docs/superpowers/2026-05-21-tally-as-built.md
git commit -m "docs(tally): v1.0.0 shipped — close out release-readiness plan"
git push origin main
```

- [ ] **Step 5: Verify update path on a fresh install**

  - Download the DMG from the GitHub Release.
  - Install + launch — sanity-check the app runs.
  - Cut a no-op v1.0.1 (`./scripts/release.sh 1.0.1`).
  - Reopen the v1.0.0 install. About → Check for updates should offer
    1.0.1.

If that round-trips successfully, the v1 release pipeline is alive.

---

## Suggested execution order

1. **Task 1** (SPM dep) — required by everything Sparkle-touching
2. **Task 2** (UpdaterController real) — depends on 1
3. **Task 3** (Info.plist + entitlements) — depends on 2; gated on EdDSA key generation
4. **Task 4** (UI wiring) — independent UX work, can land before or after 3
5. **Task 5** (dist.sh sign_update) — depends on 1 (needs Sparkle's `sign_update` binary)
6. **Task 6** (appcast bootstrap) — independent
7. **Task 7** (polish) — anytime
8. **Task 8** (manual checklist) — after 1–7 are merged
9. **Task 9** (release.sh) — after 5, 6
10. **Task 10** (run the release) — last

Tasks 4, 6, 7 are independent and can be parallelized by separate sessions.

---

## Self-review

**Out-of-scope creep check:** Plan stays scoped to v1 release surface. Does not pull in Toggl/Clio (post-v1), MAS prep (post-v1), telemetry (no spec mandate), or marketing-site work.

**External-dependency gates:** Tasks 3 (EdDSA key + appcast URL), 7 (icon), and 9 (`OWNER/REPO` placeholder + push consent) are marked **STOP** so an executing agent halts and asks instead of guessing. Without those gates the agent would either commit fake placeholders or push to the wrong remote.

**Test-coverage realism:** Sparkle's update flow is fundamentally manual to verify end-to-end — Task 2's smoke test covers "doesn't crash on init," Task 8 covers "the human verifies in real conditions," and Task 10 Step 5 covers "an actual fresh install picks up an actual new release." Pretending we can unit-test the full update pipeline would be theatre.

**Rollback story:** Each Sparkle-touching commit is small and independent. If the post-Task-10 release ships a broken Tally.app, the rollback is: delete the GitHub Release + revert the appcast commit on main. Sparkle will then either find no update (good — installed users keep working) or the prior version (also good).

**Phase nomenclature:** This plan is `v1 release readiness`, not "Phase 4." We've explicitly walked away from Phase 3B/3C labels because they implied Toggl/Clio/MAS were the next thing — they aren't. The next planning artifact after this one is a v1.1 plan that picks one of Toggl/Clio.
