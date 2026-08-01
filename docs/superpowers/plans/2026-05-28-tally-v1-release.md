# Tally v1.0.0 — Release Implementation Plan

> **For agentic workers:** Tasks use checkbox (`- [ ]`) syntax. STOP = ask the human. Depends on **Phase 1E** (`phase1e-complete` tagged).
>
> **Distribution (locked 2026-07-31):** **GitHub Releases** (signed + notarized DMG) + **Homebrew Cask**. No Sparkle, no appcast.

**Goal:** Ship open-source Tally v1.0.0 so people can:

1. Download a notarized DMG from GitHub Releases  
2. Install / upgrade with `brew install --cask tally` / `brew upgrade --cask tally`  
3. Build from source via `./scripts/build-app.sh`

**Tech stack:** Swift 6, `notarytool` / `codesign` / `stapler`, GitHub Releases, Homebrew Cask, optional Sentry Cocoa (opt-in).

**Scope decisions (locked):**
- Open source (MIT) — LICENSE already at repo root
- Harvest is the only export integration in v1; Toggl / Clio later
- Mac App Store optional / later
- Sparkle deferred indefinitely (not required for v1)

**External prerequisites:**
- Phase 1E complete (icon, polish, updates UX → Releases)
- Apple Developer ID + notarization credentials (`dist.sh` env vars)
- Public GitHub repo URL
- `gh` CLI authenticated
- Homebrew Cask PR path decided (official `homebrew-cask` vs personal tap) — Task 5 STOP

---

## File structure summary

```
scripts/
├── dist.sh                 (existing — sign + notarize + DMG; no Sparkle)
└── release.sh              (new — bump version, dist, gh release create)

packaging/homebrew/
└── tally.rb                (new — draft cask for Homebrew)

docs/legal/
└── privacy-policy.md       (new)

Apps/Tally/.../Telemetry/   (optional Sentry — Task 1)
```

---

## Milestone M1 — Optional runtime + legal

### Task 1: Opt-in Sentry (optional for OSS)

Skip entirely if you don’t want crash reporting yet — empty DSN = no-op is fine.

- [ ] Add Sentry SPM + `CrashReporter` wrapper (opt-in toggle in AI privacy panel; no screenshots / view hierarchy / breadcrumbs with user content)
- [ ] Inject `SENTRY_DSN` at build time via `build-app.sh` when set
- [ ] **STOP** for DSN, or ship with empty string
- [ ] Commit if implemented

### Task 2: Privacy policy

- [ ] `docs/legal/privacy-policy.md` — local-first, what leaves the Mac (BYOK LLMs, Harvest, optional Sentry)
- [ ] Link from AI privacy panel
- [ ] Commit

### Task 3: README install section

Root README already exists. Finish v1 polish:

- [ ] Real clone URL + Releases URL (no `OWNER/REPO` placeholders)
- [ ] Install via Homebrew (once cask name is known)
- [ ] Screenshot under `docs/images/`
- [ ] Commit

---

## Milestone M2 — Release pipeline

### Task 4: `scripts/release.sh` (GitHub Releases only)

No appcast. No `sign_update`.

```bash
#!/usr/bin/env bash
# Usage: ./scripts/release.sh 1.0.0
# Env: same as dist.sh (Developer ID + notarytool)
set -euo pipefail
VERSION="$1"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLIST="$REPO_ROOT/Apps/Tally/Sources/Tally/Resources/Info.plist"
BUILD_DIR="$REPO_ROOT/Apps/Tally/build"
DMG_NAMED="$BUILD_DIR/Tally-$VERSION.dmg"

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"
git add "$PLIST"
git diff --quiet --cached || git commit -m "chore(release): bump to $VERSION"

"$REPO_ROOT/scripts/dist.sh"
cp "$BUILD_DIR/Tally.dmg" "$DMG_NAMED"

git tag "v$VERSION"
git push origin HEAD --tags

gh release create "v$VERSION" "$DMG_NAMED#Tally-$VERSION.dmg" \
  --title "Tally $VERSION" \
  --generate-notes

echo "done: https://github.com/$(gh repo view --json nameWithOwner -q .nameWithOwner)/releases/tag/v$VERSION"
```

- [ ] Write + `chmod +x` + `bash -n`
- [ ] Commit

### Task 5: Homebrew Cask

**STOP:** Prefer a PR to [Homebrew/homebrew-cask](https://github.com/Homebrew/homebrew-cask), or a personal tap (`OWNER/homebrew-tally`) for faster iteration.

Draft cask (`packaging/homebrew/tally.rb`) — adjust URLs after the first Release exists:

```ruby
cask "tally" do
  version "1.0.0"
  sha256 "REPLACE_AFTER_FIRST_RELEASE" # shasum -a 256 Tally-1.0.0.dmg

  url "https://github.com/OWNER/REPO/releases/download/v#{version}/Tally-#{version}.dmg"
  name "Tally"
  desc "Hourly time capture for billable work"
  homepage "https://github.com/OWNER/REPO"

  depends_on macos: ">= :tahoe" # macOS 26

  app "Tally.app"

  zap trash: [
    "~/Library/Application Support/Tally",
    "~/Library/Preferences/ai.tally.app.plist",
  ]
end
```

- [ ] Add draft cask + short `packaging/homebrew/README.md` (how to bump version + sha256 after each release)
- [ ] Document README install: `brew install --cask tally` (or `brew tap …` if personal tap)
- [ ] After `v1.0.0` Release exists: compute sha256, open Homebrew PR or publish tap
- [ ] Commit draft cask before first release; finish Homebrew publish as part of Task 7

### Task 6: Smoke test (release build)

- [ ] `./scripts/build-app.sh release` (or full `dist.sh` if creds available)
- [ ] Developer ID identity on the binary (`codesign -dv`)
- [ ] About → updates opens Releases URL
- [ ] Privacy policy link works
- [ ] Homebrew draft cask `brew audit --cask` / `brew style` if tooling available

---

## Milestone M3 — Cut v1.0.0

### Task 7: Ship

- [ ] `./scripts/release.sh 1.0.0`
- [ ] Verify DMG on GitHub Releases downloads + opens Gatekeeper-clean
- [ ] Publish / update Homebrew Cask (sha256 matches the Release asset)
- [ ] `brew install --cask tally` (or tap path) on a clean machine → app launches
- [ ] `brew upgrade --cask tally` path verified with a no-op `1.0.1` if you want confidence
- [ ] Update as-built matrix: Signed DMG + Homebrew ✅; Sparkle = deferred
- [ ] Changelog + push

---

## Suggested order

1 (optional Sentry) → 2 (privacy) → 3 (README) → 4 (`release.sh`) → 5 (cask draft) → 6 (smoke) → 7 (ship)

---

## Self-review

**Releases + Brew, not Sparkle.** Artifacts live on GitHub Releases; Brew users upgrade with Homebrew; DMG users re-download from Releases (About links there).

**Cask SHA must match the asset.** Every release bumps `version` + `sha256` in the cask (Homebrew CI enforces this).

**Personal tap vs homebrew-cask:** Official cask = more discoverability, slower review. Personal tap = ship day-one. Either is fine for v1; pick at Task 5 STOP.
