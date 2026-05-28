# Tally — Sparkle self-update (not wired)

1. Add Sparkle via SPM: `https://github.com/sparkle-project/Sparkle`
2. Uncomment `UpdaterController.swift` and link `SPUStandardUpdaterController`
3. Generate EdDSA key: `./bin/generate_keys` (from Sparkle release)
4. Host `appcast.xml` with signed release DMGs
5. Set `SUFeedURL` in Info.plist

Until then, About → "Check for updates" shows a configuration notice.
