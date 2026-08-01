# Tally v1.0.0 — Release Implementation Plan

> **For agentic workers:** Tasks use checkbox (`- [ ]`) syntax for tracking. Each task is self-contained. STOP markers indicate external decisions (license choice, Sentry DSN, GitHub repo URL, signing certs) that an agent must ask the human about. This plan **depends on Phase 1E** ([phase1e-finish-1b1d](2026-05-28-tally-phase1e-finish-1b1d.md)) being complete — do not start until `phase1e-complete` is tagged. **Does not depend on Phase 1F** (pricing cancelled; open source).

**Goal:** Cut Tally v1.0.0 as an **open-source** Mac menubar app: public repo, LICENSE, signed + notarized + Sparkle-updatable DMG on GitHub Releases. After this plan completes, `./scripts/release.sh 1.0.0` produces a downloadable DMG, updates the in-repo appcast, creates a GitHub Release, and existing installs pick up future releases automatically. Source builds via `./scripts/build-app.sh` for contributors.

**Architecture:** Sparkle 2 (wired in 1E) reads `appcast/appcast.xml` from `raw.githubusercontent.com/OWNER/REPO/main/appcast/appcast.xml`. DMG assets attach to GitHub Releases. Crash telemetry via Sentry Cocoa SDK (opt-in; falls silent if no DSN is configured). Privacy policy doc is in-repo and linked from the in-app Privacy Panel. **No freemium, no license keys, no payment processor.**

**Tech stack:** Swift 6, Sparkle 2.x (1E), Sentry Cocoa SDK 8.x, `notarytool` / `codesign` / `stapler`, GitHub Releases.

**Scope decisions (locked):**
- **Open source** — all features free; Phase 1F pricing plan is superseded.
- Harvest is the only billing integration in v1. Toggl + Clio post-v1 (also free / community PRs welcome).
- Mac App Store post-v1 (optional). We ship signed + notarized DMG + source.
- Sentry is **opt-in** at first launch (privacy panel exposes the toggle).
- Privacy policy doc lives in-repo as Markdown — no third-party legal site for v1.
- **LICENSE** — STOP: human picks (MIT recommended for a Swift utility; Apache-2.0 also fine). No LICENSE = not shippable as OSS.

**External prerequisites (block plan execution):**
- Phase 1E complete (Sparkle wired, EdDSA pubkey in Info.plist, app icon present)
- Apple Developer Program membership ($99/yr) + Developer ID Application certificate in login Keychain
- App-specific password at appleid.apple.com
- LICENSE choice (Task 3 STOP)
- Sentry account + DSN (Task 1 STOP — optional for OSS; can ship with empty DSN)
- Public GitHub repo URL confirmed (Task 4 / Task 6 STOP)
- `gh` CLI installed + authenticated

---

## File structure summary

```
Apps/Tally/
├── Package.swift                                       (modify — Task 1: Sentry)
├── Sources/Tally/
│   ├── Telemetry/
│   │   └── CrashReporter.swift                         (new — Task 1)
│   ├── State/AppSettings.swift                         (modify — Task 1: sentryEnabled)
│   ├── Windows/AITab.swift                             (modify — Task 1: privacy panel toggle)
│   └── AppDelegate.swift                               (modify — Task 1)

docs/legal/
├── privacy-policy.md                                   (new — Task 2)
└── README.md                                           (new — Task 2: how to update)

README.md                                               (rewrite — Task 3)

appcast/
├── appcast.xml                                         (new — Task 5)
└── README.md                                           (new — Task 5)

scripts/
├── dist.sh                                             (modify — Task 4: sign_update)
└── release.sh                                          (new — Task 6)

docs/superpowers/
├── plans/2026-05-28-tally-v1-release.md                (this file)
└── 2026-05-21-tally-as-built.md                        (update — Task 8)
```

---

## Milestone M1 — New runtime surfaces

### Task 1: Sentry Cocoa SDK (opt-in crash reporting)

**Files:**
- Modify: `Apps/Tally/Package.swift`
- Create: `Apps/Tally/Sources/Tally/Telemetry/CrashReporter.swift`
- Modify: `Apps/Tally/Sources/Tally/State/AppSettings.swift`
- Modify: `Apps/Tally/Sources/Tally/Windows/AITab.swift` (Privacy Panel)
- Modify: `Apps/Tally/Sources/Tally/AppDelegate.swift`

- [ ] **Step 1: Add Sentry SPM dep**

```swift
// Apps/Tally/Package.swift
dependencies: [
    // ... existing TallyCore + Sparkle ...
    .package(url: "https://github.com/getsentry/sentry-cocoa", from: "8.40.0"),
],
.executableTarget(
    name: "Tally",
    dependencies: [
        // ... existing ...
        .product(name: "Sentry", package: "sentry-cocoa"),
    ],
    // ...
),
```

- [ ] **Step 2: Wrap Sentry**

`Apps/Tally/Sources/Tally/Telemetry/CrashReporter.swift`:

```swift
import Foundation
import Sentry

/// Crash + non-fatal error reporting via Sentry. Opt-in: the SDK is only
/// initialized when `AppSettings.crashReportingEnabled` is true AND a DSN
/// is configured at build time (so forked / self-built copies don't
/// silently report to our project).
@MainActor
enum CrashReporter {
    /// Set from Info.plist `SENTRY_DSN` at build time. Empty in dev builds
    /// unless the env var is set during build.
    private static var configuredDSN: String? {
        let dsn = Bundle.main.infoDictionary?["SENTRY_DSN"] as? String
        return (dsn?.isEmpty == false) ? dsn : nil
    }

    private static var started = false

    static func startIfEnabled(_ enabled: Bool) {
        guard !started, enabled, let dsn = configuredDSN else { return }
        SentrySDK.start { options in
            options.dsn = dsn
            options.environment = isReleaseBuild ? "release" : "debug"
            options.releaseName = "tally@\(Bundle.main.shortVersion)"
            options.enableAutoSessionTracking = true
            options.attachStacktrace = true
            // Privacy: never attach view hierarchies / screenshots / breadcrumbs
            // that could include user content. Tally observes window titles and
            // calendar events; we don't want those leaking via crash payloads.
            options.attachScreenshot = false
            options.attachViewHierarchy = false
            options.maxBreadcrumbs = 0
        }
        started = true
    }

    static func stop() {
        guard started else { return }
        SentrySDK.close()
        started = false
    }

    /// User toggled the setting — start or stop accordingly without
    /// requiring an app restart.
    static func apply(_ enabled: Bool) {
        if enabled {
            startIfEnabled(true)
        } else {
            stop()
        }
    }

    private static var isReleaseBuild: Bool {
#if DEBUG
        false
#else
        true
#endif
    }
}

private extension Bundle {
    var shortVersion: String {
        (infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.0.0"
    }
}
```

- [ ] **Step 3: Add the setting**

`AppSettings.swift`:

```swift
public var crashReportingEnabled: Bool

// In init() defaults:
crashReportingEnabled = false  // opt-in

// In init(from decoder:):
self.crashReportingEnabled = try c.decodeIfPresent(Bool.self, forKey: .crashReportingEnabled) ?? d.crashReportingEnabled
```

- [ ] **Step 4: Privacy Panel toggle**

In `AITab.swift`'s Privacy Panel section, append:

```swift
Toggle("Send anonymous crash reports", isOn: $settings.settings.crashReportingEnabled)
    .onChange(of: settings.settings.crashReportingEnabled) { _, enabled in
        CrashReporter.apply(enabled)
    }
Text("Stack traces of crashes are sent to our Sentry project. No window titles, calendar data, or check-in content is ever included.")
    .font(.caption)
    .foregroundStyle(Palette.bodyDim)
```

- [ ] **Step 5: Initialize at launch**

In `AppDelegate.applicationDidFinishLaunching`, after `settingsStore = SettingsStore()`:

```swift
CrashReporter.startIfEnabled(settingsStore.settings.crashReportingEnabled)
```

- [ ] **Step 6: Wire `SENTRY_DSN` into Info.plist via build env**

The DSN is injected at build time so forks don't ship our DSN by default. Modify `scripts/build-app.sh` to substitute `$SENTRY_DSN` into Info.plist if set:

```bash
# Inside build-app.sh, after copying Info.plist into the bundle:
if [ -n "${SENTRY_DSN:-}" ]; then
  /usr/libexec/PlistBuddy -c "Set :SENTRY_DSN $SENTRY_DSN" "$APP_BUNDLE/Contents/Info.plist"
else
  /usr/libexec/PlistBuddy -c "Set :SENTRY_DSN ''" "$APP_BUNDLE/Contents/Info.plist" 2>/dev/null || \
    /usr/libexec/PlistBuddy -c "Add :SENTRY_DSN string ''" "$APP_BUNDLE/Contents/Info.plist"
fi
```

And add `<key>SENTRY_DSN</key><string></string>` to the source `Info.plist` so the key exists by default.

**STOP**: human creates a Sentry project and provides the DSN. Until then, builds are no-ops (good — devs running locally don't pollute our error tracker).

- [ ] **Step 7: Build + commit**

```bash
cd Apps/Tally && swift build 2>&1 | tail -5
git add Apps/Tally/Package.swift Apps/Tally/Package.resolved \
        Apps/Tally/Sources/Tally/Telemetry/CrashReporter.swift \
        Apps/Tally/Sources/Tally/State/AppSettings.swift \
        Apps/Tally/Sources/Tally/Windows/AITab.swift \
        Apps/Tally/Sources/Tally/AppDelegate.swift \
        Apps/Tally/Sources/Tally/Resources/Info.plist \
        scripts/build-app.sh
git commit -m "feat(tally): opt-in Sentry crash reporting (no content, just traces)"
```

---

### Task 2: Privacy policy doc

In-repo markdown, linked from the in-app Privacy Panel. No third-party legal-doc site for v1.

**Files:**
- Create: `docs/legal/privacy-policy.md`
- Create: `docs/legal/README.md`
- Modify: `Apps/Tally/Sources/Tally/Windows/AITab.swift` (link)

- [ ] **Step 1: Draft the policy**

`docs/legal/privacy-policy.md` — keep this short, accurate, and honest. Sample skeleton:

```markdown
# Tally Privacy Policy

_Last updated: 2026-MM-DD_

## What Tally collects

Tally is a macOS app that observes your work activity locally on your Mac
to suggest hour-by-hour time entries. By default:

- The frontmost application name is logged every minute
- Calendar event titles from your default macOS Calendar (Calendar.app)
  are read for the current hour, if you grant Calendar permission
- The active window title is read once per minute, if you grant
  Accessibility permission

All observed data is stored locally in
`~/Library/Application Support/Tally/tally.sqlite` and never leaves your
Mac unless you opt in to one of the surfaces below.

## What may leave your Mac

### AI suggestion providers
When you choose a cloud provider (Claude or OpenAI) in Settings → AI,
Tally sends the last hour's observed app names + (optional) window
titles + (optional) calendar event titles to that provider so it can
draft suggestions. The Privacy Panel in Settings → AI always shows the
most recent request.

Local providers (Apple Foundation Models, Ollama, LM Studio) keep the
same payload entirely on-device.

### Harvest integration
If you connect a Harvest personal-access token, confirmed time entries
are pushed to your Harvest workspace. Tally never reads Harvest data
back beyond what's needed to populate the project picker.

### Crash reports (opt-in)
If you enable "Send anonymous crash reports" in Settings → AI → Privacy
Panel, stack traces of crashes are sent to our Sentry project.
**No window titles, calendar data, or check-in descriptions are included.**
We can see: which Tally version crashed, where in the code, on what
macOS version. Off by default.

## What Tally never collects

- File contents
- Browser URLs or browser tab contents
- Message bodies (Mail, Slack, iMessage, etc.)
- Keystrokes or clipboard contents
- Screenshots or screen recordings
- Microphone or camera data
- Calendar attendee names or attendee email addresses
- Network traffic

## Data deletion

Settings → About → "Delete all data" removes the entire local database.
Uninstalling the app additionally removes settings.

## Contact

This policy is part of the Tally source repository. For questions or
issues, open a GitHub issue at <REPO URL>.
```

**STOP**: confirm the placeholder REPO URL and the company / contact name with the human before committing.

- [ ] **Step 2: README for the legal dir**

`docs/legal/README.md`:

```markdown
# Legal docs

User-facing legal text. Linked from the app's Privacy Panel and from
the GitHub README.

Update process: edit the markdown file, bump the `Last updated` date,
commit. The in-app link resolves via raw.githubusercontent.com so
changes propagate without an app update.
```

- [ ] **Step 3: Link from the Privacy Panel**

In `AITab.swift`'s Privacy Panel, near the crash-report toggle:

```swift
Button("Read full privacy policy") {
    if let url = URL(string: "https://github.com/OWNER/REPO/blob/main/docs/legal/privacy-policy.md") {
        NSWorkspace.shared.open(url)
    }
}
.buttonStyle(.link)
```

- [ ] **Step 4: Build + commit**

```bash
git add docs/legal/privacy-policy.md docs/legal/README.md \
        Apps/Tally/Sources/Tally/Windows/AITab.swift
git commit -m "docs(legal): v1 privacy policy + in-app link"
```

---

### Task 3: README polish

The GitHub landing page is the first thing prospective users see. Current README is unverified.

**Files:**
- Rewrite: `README.md`

- [ ] **Step 1: Audit current state**

```bash
cat README.md
```

Note what's there. If it's a placeholder or scaffold, the rewrite is total. If it's already decent, keep what's good.

- [ ] **Step 2: Write the public README**

Target sections:

1. **What Tally is** — one paragraph, no jargon
2. **Screenshot** — at least one. Use the morning-brief card or a check-in card
3. **Install** — link to latest GitHub Release; mention macOS 14+ requirement
4. **What you'll grant** — Accessibility (optional), Calendar (optional), Network for chosen AI provider
5. **Privacy** — link to `docs/legal/privacy-policy.md`; emphasize local-first
6. **Status** — v1.0.0 ships with Harvest; Toggl + Clio post-v1
7. **Build from source** — `./scripts/build-app.sh debug --open`
8. **Contributing** — issues welcome; PRs welcome with caveats (this is a small project)
9. **License** — pick one and add to the repo (`LICENSE` file)

- [ ] **Step 3: License decision**

**STOP**: confirm with the human:
- MIT? Apache 2.0? Custom? Closed-source?
- Add `LICENSE` file at repo root with the chosen license.

- [ ] **Step 4: Take the screenshot**

```bash
./scripts/build-app.sh debug --open
# Trigger a sample check-in via menubar
# Cmd-Shift-4-Space to capture the notch card
# Save as docs/images/check-in.png
```

Reference from README: `![Tally check-in](docs/images/check-in.png)`

- [ ] **Step 5: Commit**

```bash
git add README.md LICENSE docs/images/
git commit -m "docs(tally): public README + LICENSE for v1 launch"
```

---

## Milestone M2 — Release pipeline

### Task 4: Extend `dist.sh` to sign + emit appcast entry

**Files:**
- Modify: `scripts/dist.sh`

- [ ] **Step 1: Add EdDSA signing after DMG creation**

After the `hdiutil create` line:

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

`sign_update` prints `sparkle:edSignature="…" length="…"` — `release.sh` injects that into `appcast.xml`.

- [ ] **Step 2: Syntax check + commit**

```bash
bash -n scripts/dist.sh && echo "syntax OK"
git add scripts/dist.sh
git commit -m "feat(dist): dist.sh emits Sparkle appcast signature fragment"
```

---

### Task 5: Bootstrap the appcast

**Files:**
- Create: `appcast/appcast.xml`
- Create: `appcast/README.md`

- [ ] **Step 1: Empty feed**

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

Sparkle feed served at:

https://raw.githubusercontent.com/OWNER/REPO/main/appcast/appcast.xml

`Info.plist`'s `SUFeedURL` must match exactly.

## How releases land here

`scripts/release.sh vX.Y.Z` appends an `<item>` element pointing at the
DMG attached to the matching GitHub Release. Signatures come from
`sign_update` (inside `dist.sh`). Both signature and length are
required — Sparkle rejects mismatches.

## Manual editing

Don't. Use `release.sh`. If you must hand-fix a broken entry, edit,
commit, push to main — `raw.githubusercontent.com` serves directly from
main so changes are live within a minute.
```

- [ ] **Step 3: Commit**

```bash
git add appcast/appcast.xml appcast/README.md
git commit -m "feat(release): bootstrap empty Sparkle appcast feed"
```

---

### Task 6: `scripts/release.sh` one-shot driver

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
# authenticated. SENTRY_DSN should be set so the built binary phones
# home for opt-in crash reports.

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
DMG_NAMED="$BUILD_DIR/Tally-$VERSION.dmg"

echo "→ bump CFBundleShortVersionString to $VERSION"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"

if ! git diff --quiet "$PLIST"; then
  git add "$PLIST"
  git commit -m "chore(release): bump to $VERSION"
fi

echo "→ dist.sh (build, sign, notarize, dmg, sign_update)"
"$REPO_ROOT/scripts/dist.sh"

if [ ! -f "$BUILD_DIR/Tally.appcast.fragment" ]; then
  echo "error: dist.sh did not produce Tally.appcast.fragment"
  exit 1
fi

cp "$DMG" "$DMG_NAMED"

SIG_FRAGMENT="$(cat "$BUILD_DIR/Tally.appcast.fragment")"
GH_REPO="$(gh repo view --json nameWithOwner --jq .nameWithOwner)"
DMG_URL="https://github.com/$GH_REPO/releases/download/v$VERSION/Tally-$VERSION.dmg"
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
awk -v item="$ITEM" '/<\/channel>/ { print item } { print }' "$APPCAST" > "$APPCAST.tmp"
mv "$APPCAST.tmp" "$APPCAST"

git add "$APPCAST"
git commit -m "release: appcast entry for $VERSION"

echo "→ tag + push"
git tag "v$VERSION"
git push origin HEAD --tags

echo "→ create GitHub Release"
gh release create "v$VERSION" "$DMG_NAMED#Tally-$VERSION.dmg" \
  --title "Tally $VERSION" \
  --generate-notes

echo "done: v$VERSION shipped"
```

- [ ] **Step 2: Mark executable + syntax check**

```bash
chmod +x scripts/release.sh
bash -n scripts/release.sh && echo "syntax OK"
```

- [ ] **Step 3: Commit**

```bash
git add scripts/release.sh
git commit -m "feat(release): one-shot release.sh driver (version + dist + appcast + gh)"
```

---

## Milestone M3 — Cut the release

### Task 7: Final smoke test (release configuration)

- [ ] **Step 1: Build release**

```bash
SENTRY_DSN="$YOUR_DSN" ./scripts/build-app.sh release --open
```

- [ ] **Step 2: Sanity-check the running app**

  - [ ] App icon is the final asset (not the 1E interim, if interim was used)
  - [ ] About → "Check for updates" opens Sparkle UI (empty feed → "you're up to date")
  - [ ] About → "How Tally works" renders
  - [ ] Settings → AI → Privacy Panel shows the crash-reporting toggle
  - [ ] Settings → AI → "Read full privacy policy" opens the GitHub markdown view
  - [ ] No "debug" / "Tally Dev" identity in `codesign -dv`:

    ```bash
    codesign -dv --verbose=4 Apps/Tally/build/Tally.app 2>&1 | grep Authority
    ```

    Should read `Authority=Developer ID Application: <your name> (TEAMID)`

  - [ ] Crash reporting opt-in OFF by default; toggling ON doesn't crash

- [ ] **Step 3: Force a test crash** (optional but recommended)

Add a hidden menubar item temporarily for testing, or use `SentrySDK.crash()` from the LLDB console while the app is running with opt-in ON. Verify the crash appears in the Sentry dashboard. Remove the temporary trigger before committing.

---

### Task 8: Cut v1.0.0 + update as-built

- [ ] **Step 1: Run the release**

```bash
SENTRY_DSN="$YOUR_DSN" ./scripts/release.sh 1.0.0
```

Expected output: build → sign → notarize → DMG → sign_update → appcast updated → git push → GitHub Release created with DMG attached.

- [ ] **Step 2: Verify the update round-trip**

  - Download the DMG from the GitHub Release page
  - Install + launch on a clean machine (or a clean user account)
  - Cut a no-op v1.0.1: `./scripts/release.sh 1.0.1`
  - Reopen the v1.0.0 install. About → Check for updates should offer 1.0.1

If round-trip works, the pipeline is alive.

- [ ] **Step 3: Update as-built**

`docs/superpowers/2026-05-21-tally-as-built.md`:

```diff
- | Signed DMG + Sparkle | 1 | 1C Task 6 / 1D ✅ | `build-app.sh` + `scripts/dist.sh`; Sparkle stub only |
+ | Signed DMG + Sparkle | 1 | 1C / 1D / 1E / v1 ✅ | Done — Sparkle 2 wired in 1E, EdDSA-signed appcast at `appcast/appcast.xml`; tag `v1.0.0` |
```

Queue:

```diff
- 7. **v1 release** — [plan](plans/2026-05-28-tally-v1-release.md) ...
+ 7. ~~v1 release~~ — [plan](plans/2026-05-28-tally-v1-release.md) ✅ tagged `v1.0.0`
+ 8. **v1.1 — pick one of Toggl / Clio** (plan TBD)
```

Changelog:

```diff
+ | 2026-MM-DD | v1.0.0 shipped: Sparkle-updatable signed DMG via GitHub Releases; opt-in Sentry crash reporting; privacy policy + public README + LICENSE in repo. Toggl + Clio + MAS remain post-v1 |
```

- [ ] **Step 4: Commit + announce**

```bash
git add docs/superpowers/2026-05-21-tally-as-built.md
git commit -m "docs(tally): v1.0.0 shipped — close release plan"
git push origin main
```

Optional: post a launch note somewhere (Mastodon / Hacker News / wherever your audience is). That's a GTM activity, not a code task — out of scope.

---

## Suggested execution order

1. **Task 1** (Sentry) — can land anytime after 1E; STOP for DSN
2. **Task 2** (privacy policy) — independent
3. **Task 3** (README + LICENSE + screenshot) — independent; STOP for license choice
4. **Task 4** (dist.sh sign_update) — depends on 1E having Sparkle in `.build/checkouts`
5. **Task 5** (appcast bootstrap) — independent
6. **Task 6** (release.sh) — after 4, 5
7. **Task 7** (smoke test) — after 1, 2, 3 (everything user-visible must be in place)
8. **Task 8** (cut v1.0.0) — last

Tasks 1, 2, 3 are independent and can be parallelized.

---

## Self-review

**Dependency on 1E is hard.** Sparkle real, Info.plist EdDSA pubkey, About/menubar update wiring, app icon — all in 1E. This plan assumes those are done. If 1E slips, this plan stalls.

**External-decision gates:** Task 1 (Sentry DSN), Task 2 (repo URL + contact), Task 3 (license choice + screenshot direction) are explicit STOPs. Without those, the agent shouldn't proceed.

**Test-coverage realism:** Crash reporting is intentionally **not** unit-tested. The opt-in flow is a single state mutation; the real verification is Task 7 Step 3's controlled crash. Sparkle's update round-trip in Task 8 Step 2 is the only meaningful integration test, and it requires real releases.

**Privacy posture:** Crash reports are opt-in, with screenshot/view-hierarchy/breadcrumbs all forcibly off. The privacy policy explicitly enumerates what's collected (and what's not) for each network surface. Matches Tally's local-first identity.

**License is in the plan, not above it.** I'm not picking a license unilaterally — it's a STOP. MIT is the default reasonable choice for a small Mac utility; the human gets to confirm.

**Rollback story:** If v1.0.0 ships broken:
- Delete the GitHub Release
- Revert the appcast commit on main
- Installed users continue working on v1.0.0 (broken or not — they have no newer feed to fetch); cut v1.0.1 with the fix

**What this plan deliberately doesn't include:**
- Toggl + Clio sinks (post-v1)
- Mac App Store (post-v1)
- "What's new" panel on auto-update (post-v1; Sparkle supports it, polish it later)
- Localization (English-only acceptable for v1)
- Marketing site / paid freemium (cancelled — open source)
- A help-docs website (the in-app "How Tally works" + the public privacy policy cover this for v1)
