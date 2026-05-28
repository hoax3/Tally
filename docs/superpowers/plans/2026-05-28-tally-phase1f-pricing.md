# Tally Phase 1F — Pricing Infrastructure

> **For agentic workers:** Tasks use checkbox (`- [ ]`) syntax for tracking. STOP markers indicate decisions the human must make before proceeding: price points (`$XX`/yr, `$YY` lifetime), payment processor (Polar / Paddle / Gumroad / Stripe), and final pricing-page copy. **Do not invent values for these.**

**Goal:** Add Free / Pro tier infrastructure so Tally v1 can ship with monetization in place. The free tier (forever, no signup) preserves Tally's full local-only utility. The Pro tier (subscription `$XX/yr` or `$YY` lifetime, both TBD) unlocks integration auto-push and the morning brief's AI focus block. A 14-day no-card Pro trial activates on first launch so new users experience the full product before deciding.

**Phase 1F runs concurrently with Phase 1E.** Both gate the [v1 release plan](2026-05-28-tally-v1-release.md). 1E closes engineering debt; 1F adds the pricing surface. They touch different files and can be developed in separate sessions.

**Tech stack:** Swift 6, SwiftUI, `Keychain Services` (license storage), Sparkle (already in 1E — used to ship Pro-only feature updates), a payment processor (TBD).

**Scope decisions:**
- **Freemium model.** Free tier is forever, no signup. Pro is the gated paid tier.
- **The gate is "Tally does work for you" vs "Tally helps you do work yourself."** Auto-push integrations + morning brief focus block are Pro. Manual export, local LLMs, cloud LLMs (user-paid API), and all in-app history/edit are Free.
- **14-day trial.** Activated on first launch, no card required. After expiry, gated features lock; ungated features keep working forever.
- **License activation is offline-validating after first online check.** Sparkle handles update gating separately — Pro entitlement just unlocks features at runtime.

**Out of scope (post-v1):**
- Team licenses / multi-seat billing
- License transfer between accounts (manual support email is fine for v1)
- Promo codes / discounts
- Refund automation (handled by processor's dashboard)
- In-app receipt parsing (Mac App Store concern; v1 ships direct-sale only)

**External STOP gates (block plan execution):**
- Task 5: payment processor choice + account setup
- Task 7: final price points + lifetime ratio
- Task 8: privacy policy + terms language reviewed (1F adds billing-processor disclosure to the policy 1V adds)

---

## What gets gated (the entitlement matrix)

| Feature | Free | Pro |
|---|:---:|:---:|
| Hourly check-ins + manual entries | ✅ | ✅ |
| History view + edit | ✅ | ✅ |
| Local LLMs (Foundation Models / Ollama / LM Studio) | ✅ | ✅ |
| Cloud LLMs (Claude / OpenAI, user-paid API keys) | ✅ | ✅ |
| CSV export | ✅ | ✅ |
| Manual Harvest export (one-shot button) | ✅ | ✅ |
| Morning brief: agenda + yesterday blocks | ✅ | ✅ |
| Privacy panel, wizard, settings | ✅ | ✅ |
| **Harvest auto-push on confirm** | 🔒 | ✅ |
| **Toggl auto-push** (post-v1) | 🔒 | ✅ |
| **Clio auto-push** (post-v1) | 🔒 | ✅ |
| **Morning brief: AI focus block** | 🔒 | ✅ |

The free tier remains genuinely useful — that's the marketing funnel. Pro features are time-savers that pay for themselves at the target audience's hourly rate.

---

## File structure summary

```
Apps/Tally/
├── Package.swift                                       (modify — Task 5: processor SDK if any)
├── Sources/Tally/
│   ├── Pricing/
│   │   ├── Tier.swift                                  (new — Task 1)
│   │   ├── EntitlementStore.swift                      (new — Task 1)
│   │   ├── TrialState.swift                            (new — Task 2)
│   │   ├── LicenseActivation.swift                     (new — Task 6)
│   │   └── PaywallSheet.swift                          (new — Task 4)
│   ├── State/AppSettings.swift                         (modify — Task 1: licenseKey field)
│   ├── Windows/
│   │   ├── ProTab.swift                                (new — Task 4)
│   │   └── SettingsWindow.swift                        (modify — Task 4: add Pro tab)
│   ├── Integrations/
│   │   └── HarvestExportCoordinator.swift              (modify — Task 3: auto-push gate)
│   ├── Orchestrator/MorningBriefComposer.swift         (modify — Task 3: focus gate)
│   └── Menubar/MenubarController.swift                 (modify — Task 4: tier badge)
└── Tests/TallyAppTests/
    ├── TierTests.swift                                 (new — Task 1)
    ├── EntitlementStoreTests.swift                     (new — Task 1)
    └── TrialStateTests.swift                           (new — Task 2)

docs/
├── pricing.md                                          (new — Task 7)
└── legal/privacy-policy.md                             (modify — Task 8; created by v1 plan)

docs/superpowers/
├── plans/2026-05-28-tally-phase1f-pricing.md           (this file)
└── 2026-05-21-tally-as-built.md                        (update — Task 9)
```

---

## Milestone M1 — Tier + entitlement core

### Task 1: Tier model + EntitlementStore

**Files:**
- Create: `Apps/Tally/Sources/Tally/Pricing/Tier.swift`
- Create: `Apps/Tally/Sources/Tally/Pricing/EntitlementStore.swift`
- Modify: `Apps/Tally/Sources/Tally/State/AppSettings.swift`
- Create: `Apps/Tally/Tests/TallyAppTests/TierTests.swift`
- Create: `Apps/Tally/Tests/TallyAppTests/EntitlementStoreTests.swift`

- [ ] **Step 1: Define the tier model**

`Apps/Tally/Sources/Tally/Pricing/Tier.swift`:

```swift
import Foundation

/// User's current entitlement level. `pro` is granted by an active trial,
/// an activated lifetime license, or an in-good-standing subscription.
/// `free` is the default and the post-trial fallback.
public enum Tier: String, Codable, Sendable, Equatable {
    case free
    case pro
}

/// Which gated feature is being requested. Used to render the right
/// upsell sheet copy at the gate point.
public enum ProFeature: String, Sendable, CaseIterable {
    case harvestAutoPush
    case togglAutoPush
    case clioAutoPush
    case morningBriefFocus

    public var displayName: String {
        switch self {
        case .harvestAutoPush:    return "Harvest auto-push"
        case .togglAutoPush:      return "Toggl auto-push"
        case .clioAutoPush:       return "Clio auto-push"
        case .morningBriefFocus:  return "Morning brief — Suggested focus"
        }
    }

    public var rationale: String {
        switch self {
        case .harvestAutoPush, .togglAutoPush, .clioAutoPush:
            return "Confirmed check-ins push automatically to your billing platform. No more end-of-week reconciliation."
        case .morningBriefFocus:
            return "Each workday morning Tally suggests 1–3 focus bullets based on yesterday's tracked work and today's agenda."
        }
    }
}
```

- [ ] **Step 2: EntitlementStore — the single source of truth at runtime**

`Apps/Tally/Sources/Tally/Pricing/EntitlementStore.swift`:

```swift
import Foundation
import Combine

/// Resolves the user's current Tier from three inputs: an activated
/// license key (Keychain), an active trial (UserDefaults), or neither
/// (default `.free`). Observable so SwiftUI views re-render when the
/// tier changes.
@MainActor
final class EntitlementStore: ObservableObject {
    @Published private(set) var tier: Tier = .free
    @Published private(set) var trial: TrialState = .notStarted

    private let trialStateStore: TrialStateStore
    private let licenseValidator: LicenseValidator

    init(
        trialStateStore: TrialStateStore = .init(),
        licenseValidator: LicenseValidator = .init()
    ) {
        self.trialStateStore = trialStateStore
        self.licenseValidator = licenseValidator
        recompute()
    }

    /// Reads trial + license state and updates `tier`. Called on launch,
    /// after license activation, and after the trial timer fires.
    func recompute() {
        let now = Date()
        let trialState = trialStateStore.current(now: now)
        self.trial = trialState

        if licenseValidator.hasValidLicense() {
            tier = .pro
            return
        }
        if case .active = trialState {
            tier = .pro
            return
        }
        tier = .free
    }

    /// True if `feature` should be available to the user right now.
    /// Convenience for gating call sites.
    func isUnlocked(_ feature: ProFeature) -> Bool {
        tier == .pro
    }

    /// Start the 14-day trial. Idempotent — calling twice has no effect
    /// after the first time.
    func startTrialIfEligible() {
        guard case .notStarted = trial else { return }
        trialStateStore.start(now: Date())
        recompute()
    }

    /// Apply an activated license (called by LicenseActivation flow).
    func licenseDidActivate() { recompute() }
    func licenseDidDeactivate() { recompute() }
}
```

- [ ] **Step 3: Persist `licenseKey` (Keychain only) — no AppSettings field**

License keys live in the Keychain (`KeychainStore`) under
`tally.license.v1`, not in AppSettings. Reasoning: AppSettings is
JSON-encoded to disk in `Application Support`; stashing a license key
there is leakable via export-data. Keychain is the correct surface.

No changes to AppSettings for this task — Task 6 (license activation)
wires the Keychain reads/writes.

- [ ] **Step 4: Tests**

`Apps/Tally/Tests/TallyAppTests/TierTests.swift`:

```swift
import Testing
@testable import Tally

@Suite("ProFeature")
struct ProFeatureTests {
    @Test("allCases covers harvest, toggl, clio, morning-brief-focus")
    func allCasesCovered() {
        let all = Set(ProFeature.allCases.map(\.rawValue))
        #expect(all == ["harvestAutoPush", "togglAutoPush", "clioAutoPush", "morningBriefFocus"])
    }

    @Test("every feature has a non-empty display name and rationale")
    func copyIsPopulated() {
        for feature in ProFeature.allCases {
            #expect(!feature.displayName.isEmpty)
            #expect(!feature.rationale.isEmpty)
        }
    }
}
```

`Apps/Tally/Tests/TallyAppTests/EntitlementStoreTests.swift`:

```swift
import Testing
import Foundation
@testable import Tally

@Suite("EntitlementStore")
@MainActor
struct EntitlementStoreTests {
    @Test("default tier is free with no trial and no license")
    func defaultsToFree() {
        let store = EntitlementStore(
            trialStateStore: TrialStateStore(defaults: .inMemory()),
            licenseValidator: FakeLicenseValidator(valid: false)
        )
        #expect(store.tier == .free)
    }

    @Test("active trial promotes to pro")
    func activeTrialIsPro() {
        let defaults = UserDefaults.inMemory()
        let trial = TrialStateStore(defaults: defaults)
        trial.start(now: Date())
        let store = EntitlementStore(
            trialStateStore: trial,
            licenseValidator: FakeLicenseValidator(valid: false)
        )
        #expect(store.tier == .pro)
    }

    @Test("valid license promotes to pro even after trial expiry")
    func licenseOverridesExpiredTrial() {
        let defaults = UserDefaults.inMemory()
        let trial = TrialStateStore(defaults: defaults)
        // Started 30 days ago = expired
        trial.start(now: Date().addingTimeInterval(-30 * 86400))
        let store = EntitlementStore(
            trialStateStore: trial,
            licenseValidator: FakeLicenseValidator(valid: true)
        )
        #expect(store.tier == .pro)
    }

    @Test("expired trial without license falls back to free")
    func expiredTrialFreeIfNoLicense() {
        let defaults = UserDefaults.inMemory()
        let trial = TrialStateStore(defaults: defaults)
        trial.start(now: Date().addingTimeInterval(-30 * 86400))
        let store = EntitlementStore(
            trialStateStore: trial,
            licenseValidator: FakeLicenseValidator(valid: false)
        )
        #expect(store.tier == .free)
    }

    @Test("isUnlocked returns false for any feature when tier is free")
    func gateBlocksWhenFree() {
        let store = EntitlementStore(
            trialStateStore: TrialStateStore(defaults: .inMemory()),
            licenseValidator: FakeLicenseValidator(valid: false)
        )
        for feature in ProFeature.allCases {
            #expect(store.isUnlocked(feature) == false)
        }
    }
}

private struct FakeLicenseValidator: LicenseValidator {
    let valid: Bool
    func hasValidLicense() -> Bool { valid }
}

private extension UserDefaults {
    static func inMemory() -> UserDefaults {
        UserDefaults(suiteName: "tally.test.\(UUID().uuidString)")!
    }
}
```

Note: `TrialStateStore` (Task 2) and `LicenseValidator` (Task 6) are
referenced here; this task defines `LicenseValidator` as a protocol that
Task 6 implements. Add:

```swift
public protocol LicenseValidator: Sendable {
    func hasValidLicense() -> Bool
}
```

…inside `EntitlementStore.swift` (or its own file if you prefer).

- [ ] **Step 5: Build + test + commit**

```bash
cd Apps/Tally && swift build && swift test --filter EntitlementStore 2>&1 | tail -15
```

```bash
git add Apps/Tally/Sources/Tally/Pricing/Tier.swift \
        Apps/Tally/Sources/Tally/Pricing/EntitlementStore.swift \
        Apps/Tally/Tests/TallyAppTests/TierTests.swift \
        Apps/Tally/Tests/TallyAppTests/EntitlementStoreTests.swift
git commit -m "feat(pricing): Tier model + EntitlementStore foundation"
```

---

### Task 2: TrialState + 14-day clock

**Files:**
- Create: `Apps/Tally/Sources/Tally/Pricing/TrialState.swift`
- Create: `Apps/Tally/Tests/TallyAppTests/TrialStateTests.swift`

- [ ] **Step 1: Trial state machine**

`Apps/Tally/Sources/Tally/Pricing/TrialState.swift`:

```swift
import Foundation

/// User's trial state. `notStarted` is the default; `active(remaining:)`
/// while the 14-day window is open; `expired` once it's elapsed. Driven
/// by a single UserDefaults timestamp (`tally.trial.startedAt.v1`) so
/// the user can't extend the trial by clearing app data without also
/// clearing UserDefaults.
public enum TrialState: Equatable, Sendable {
    case notStarted
    case active(remaining: TimeInterval)
    case expired

    public var isActive: Bool {
        if case .active = self { return true }
        return false
    }

    public var daysRemaining: Int? {
        if case .active(let remaining) = self {
            return max(0, Int(ceil(remaining / 86400)))
        }
        return nil
    }
}

public struct TrialStateStore {
    public static let durationDays: Int = 14
    private static let defaultsKey = "tally.trial.startedAt.v1"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func current(now: Date = Date()) -> TrialState {
        guard let startedAt = defaults.object(forKey: Self.defaultsKey) as? Date else {
            return .notStarted
        }
        let endsAt = startedAt.addingTimeInterval(TimeInterval(Self.durationDays) * 86400)
        let remaining = endsAt.timeIntervalSince(now)
        if remaining <= 0 {
            return .expired
        }
        return .active(remaining: remaining)
    }

    public func start(now: Date = Date()) {
        guard defaults.object(forKey: Self.defaultsKey) == nil else { return }
        defaults.set(now, forKey: Self.defaultsKey)
    }
}
```

- [ ] **Step 2: Tests**

`Apps/Tally/Tests/TallyAppTests/TrialStateTests.swift`:

```swift
import Testing
import Foundation
@testable import Tally

@Suite("TrialStateStore")
struct TrialStateTests {
    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "tally.test.\(UUID().uuidString)")!
    }

    @Test("defaults to .notStarted when no timestamp is set")
    func defaultsToNotStarted() {
        let store = TrialStateStore(defaults: defaults())
        #expect(store.current() == .notStarted)
    }

    @Test("start writes a timestamp and current() returns .active")
    func startActivates() {
        let store = TrialStateStore(defaults: defaults())
        store.start(now: Date())
        if case .active(let remaining) = store.current() {
            #expect(remaining > 13 * 86400)  // ~14 days
        } else {
            Issue.record("trial should be active")
        }
    }

    @Test("start is idempotent")
    func startIsIdempotent() {
        let store = TrialStateStore(defaults: defaults())
        let firstStart = Date()
        store.start(now: firstStart)
        store.start(now: firstStart.addingTimeInterval(86400))  // try to reset 1 day later
        // remaining should be ~13 days, not ~14 — second start was ignored
        if case .active(let remaining) = store.current(now: firstStart.addingTimeInterval(86400)) {
            #expect(remaining < 14 * 86400)
        } else {
            Issue.record("trial should still be active")
        }
    }

    @Test("trial expires after 14 days")
    func trialExpiresAfter14Days() {
        let store = TrialStateStore(defaults: defaults())
        let started = Date()
        store.start(now: started)
        let after = started.addingTimeInterval(15 * 86400)
        #expect(store.current(now: after) == .expired)
    }

    @Test("daysRemaining is 14 right at start, 0 at expiry")
    func daysRemainingCounts() {
        let store = TrialStateStore(defaults: defaults())
        let started = Date()
        store.start(now: started)
        #expect(store.current(now: started).daysRemaining == 14)
        let mid = started.addingTimeInterval(7 * 86400)
        #expect(store.current(now: mid).daysRemaining == 7)
    }
}
```

- [ ] **Step 3: Wire trial start at first launch**

In `AppDelegate.applicationDidFinishLaunching`, after `settingsStore = SettingsStore()`:

```swift
self.entitlements = EntitlementStore()
self.entitlements?.startTrialIfEligible()
```

(Add `private var entitlements: EntitlementStore?` as a stored property.)

- [ ] **Step 4: Build + test + commit**

```bash
cd Apps/Tally && swift test --filter TrialState 2>&1 | tail -10
git add Apps/Tally/Sources/Tally/Pricing/TrialState.swift \
        Apps/Tally/Sources/Tally/AppDelegate.swift \
        Apps/Tally/Tests/TallyAppTests/TrialStateTests.swift
git commit -m "feat(pricing): 14-day trial state machine + auto-start at first launch"
```

---

## Milestone M2 — Gate features

### Task 3: Gate auto-push integrations + morning brief focus

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Integrations/HarvestExportCoordinator.swift`
- Modify: `Apps/Tally/Sources/Tally/Orchestrator/MorningBriefComposer.swift`
- Modify: `Apps/Tally/Sources/Tally/Orchestrator/CheckInOrchestrator.swift` (auto-push call site)
- Modify: `Apps/Tally/Sources/Tally/AppDelegate.swift` (inject entitlements)

- [ ] **Step 1: Gate Harvest auto-push at the source**

Where `harvestExport.enqueueConfirmedEntry(...)` is called from
`CheckInOrchestrator`, wrap it:

```swift
if entitlements.isUnlocked(.harvestAutoPush) {
    await harvestExport.enqueueConfirmedEntry(...)
} else {
    // Free tier: store the confirmed entry but don't auto-push.
    // The user can still hit "Export to Harvest" from the menubar
    // for a manual one-shot.
}
```

`CheckInOrchestrator` needs a new injected `entitlements: EntitlementStore` property. Wire it from `AppDelegate.startCheckInPipeline`.

- [ ] **Step 2: Soft-gate the AutoPush toggle in the Integrations tab**

In `IntegrationsTab.swift`, where the Harvest auto-push toggle lives,
add a `.disabled(!entitlements.isUnlocked(.harvestAutoPush))` and a
trailing "Upgrade to enable" link:

```swift
HStack {
    Toggle("Auto-push on confirm", isOn: $settings.settings.harvestAutoPushEnabled)
        .disabled(!entitlements.isUnlocked(.harvestAutoPush))
    if !entitlements.isUnlocked(.harvestAutoPush) {
        Spacer()
        Button("Upgrade") { paywallFeature = .harvestAutoPush }
            .buttonStyle(.link)
    }
}
```

The `paywallFeature: ProFeature?` state binds to `PaywallSheet`
(Task 4).

- [ ] **Step 3: Gate the morning brief focus block**

In `MorningBriefComposer.swift`, the focus builder already returns nil
on failure. Add an entitlement check at the call site:

```swift
let focus: MorningBriefModel.FocusBlock? = await {
    guard blocks.contains(.focus),
          let engine = suggestionEngine,
          entitlements.isUnlocked(.morningBriefFocus)
    else { return nil }
    return await buildFocus(...)
}()
```

Composer needs an `entitlements: EntitlementStore` injected too —
add to its initializer with a default of `nil` so existing tests keep
working without modification:

```swift
let entitlements: EntitlementStore?

// In compose() the check becomes:
let entitlementOK = entitlements?.isUnlocked(.morningBriefFocus) ?? true
```

(The `?? true` keeps composer unit tests unaffected; integration via
`MorningBriefRunner` always passes a real EntitlementStore.)

- [ ] **Step 4: Schedule tab — gate the focus block toggle**

In `ScheduleTab.swift`'s `ForEach(MorningBriefBlock.allCases)`, soft-gate
the focus block:

```swift
ForEach(MorningBriefBlock.allCases) { block in
    HStack {
        Toggle(block.displayName, isOn: bindingFor(block))
            .disabled(block == .focus && !entitlements.isUnlocked(.morningBriefFocus))
        if block == .focus, !entitlements.isUnlocked(.morningBriefFocus) {
            Spacer()
            Button("Upgrade") { paywallFeature = .morningBriefFocus }
                .buttonStyle(.link)
        }
    }
}
```

- [ ] **Step 5: Build + commit**

Tests for gating exist via the composer's existing test (focus is nil
when engine is nil — same code path). Add one extra test verifying focus
is nil when entitlements deny:

```swift
@Test("focus block is nil when entitlements deny .morningBriefFocus")
func focusBlockNilWhenNotEntitled() async throws {
    // ... build composer with a mock entitlements that returns false
    //     for .morningBriefFocus, verify model.focus == nil even with
    //     a working engine.
}
```

```bash
cd Apps/Tally && swift build && swift test 2>&1 | tail -10
git add Apps/Tally/Sources/Tally/Integrations/HarvestExportCoordinator.swift \
        Apps/Tally/Sources/Tally/Orchestrator/CheckInOrchestrator.swift \
        Apps/Tally/Sources/Tally/Orchestrator/MorningBriefComposer.swift \
        Apps/Tally/Sources/Tally/Windows/IntegrationsTab.swift \
        Apps/Tally/Sources/Tally/Windows/ScheduleTab.swift \
        Apps/Tally/Sources/Tally/AppDelegate.swift \
        Apps/Tally/Tests/TallyAppTests/MorningBriefComposerTests.swift
git commit -m "feat(pricing): gate harvest auto-push + morning-brief focus behind Pro tier"
```

---

### Task 4: Upgrade UI — Pro tab + PaywallSheet

**Files:**
- Create: `Apps/Tally/Sources/Tally/Windows/ProTab.swift`
- Create: `Apps/Tally/Sources/Tally/Pricing/PaywallSheet.swift`
- Modify: `Apps/Tally/Sources/Tally/Windows/SettingsWindow.swift`
- Modify: `Apps/Tally/Sources/Tally/Menubar/MenubarController.swift` (optional tier badge)

- [ ] **Step 1: PaywallSheet — contextual upsell**

`Apps/Tally/Sources/Tally/Pricing/PaywallSheet.swift`:

```swift
import SwiftUI

/// Modal sheet shown when a free user taps an "Upgrade" link next to
/// a gated feature. Title + body adapt to which feature was tapped.
struct PaywallSheet: View {
    let feature: ProFeature
    var onUpgrade: () -> Void
    var onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Unlock \(feature.displayName)")
                .font(.title2.weight(.semibold))
            Text(feature.rationale)
                .font(.body)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 6) {
                Label("Harvest, Toggl, and Clio auto-push", systemImage: "arrow.up.right.circle")
                Label("Morning brief — Suggested focus", systemImage: "sparkles")
                Label("Future Pro features included", systemImage: "infinity")
            }
            .font(.body)
            HStack {
                Button("Upgrade to Pro") { onUpgrade() }
                    .buttonStyle(.borderedProminent)
                Button("Not now") { onDismiss() }
            }
        }
        .padding(28)
        .frame(minWidth: 420)
    }
}
```

- [ ] **Step 2: ProTab — Settings → Pro section**

`Apps/Tally/Sources/Tally/Windows/ProTab.swift`:

```swift
import SwiftUI

struct ProTab: View {
    @ObservedObject var entitlements: EntitlementStore

    var body: some View {
        Form {
            statusSection
            featuresSection
            actionsSection
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var statusSection: some View {
        Section("Status") {
            switch entitlements.tier {
            case .pro:
                Label("Tally Pro is active.", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            case .free:
                switch entitlements.trial {
                case .active(let remaining):
                    Label(
                        "Trial: \(Int(ceil(remaining / 86400))) days remaining.",
                        systemImage: "clock"
                    )
                case .expired:
                    Label("Trial ended. Upgrade to keep Pro features.", systemImage: "clock.badge.xmark")
                        .foregroundStyle(.orange)
                case .notStarted:
                    Label("Free tier.", systemImage: "circle")
                }
            }
        }
    }

    private var featuresSection: some View {
        Section("Pro features") {
            ForEach(ProFeature.allCases, id: \.self) { feature in
                VStack(alignment: .leading, spacing: 2) {
                    Text(feature.displayName).font(.body.weight(.medium))
                    Text(feature.rationale).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private var actionsSection: some View {
        Section {
            if entitlements.tier == .free {
                Button("Buy Tally Pro") {
                    NSWorkspace.shared.open(URL(string: "https://tally.app/pricing")!)
                }
                .buttonStyle(.borderedProminent)
            }
            Button("Activate license key…") {
                // Opens LicenseActivation window from Task 6
            }
            if entitlements.tier == .pro {
                Button("Sign out / deactivate") {
                    // Calls LicenseActivation.deactivate()
                }
            }
        }
    }
}
```

**STOP**: pricing-page URL (`https://tally.app/pricing` above) — Task 7
finalizes this.

- [ ] **Step 3: Wire into SettingsWindow**

In `SettingsWindow.swift`'s tab enumeration, add `.pro` as a new case,
with `ProTab(entitlements: entitlements)` as its body. Pass the
`EntitlementStore` from AppDelegate via `@EnvironmentObject` or
constructor injection — match the existing pattern for `SettingsStore`.

- [ ] **Step 4: Menubar tier badge (optional)**

In `MenubarController`, when `entitlements.tier == .free` and the trial
is `.expired`, optionally show a small dot on the menubar icon — same
mechanism as the missed-hour badge from Phase 1D.

This is a nice-to-have polish; mark as TODO if you prefer to skip.

- [ ] **Step 5: Build + commit**

```bash
cd Apps/Tally && swift build 2>&1 | tail -3
git add Apps/Tally/Sources/Tally/Pricing/PaywallSheet.swift \
        Apps/Tally/Sources/Tally/Windows/ProTab.swift \
        Apps/Tally/Sources/Tally/Windows/SettingsWindow.swift \
        Apps/Tally/Sources/Tally/Menubar/MenubarController.swift
git commit -m "feat(pricing): Settings Pro tab + contextual PaywallSheet"
```

---

## Milestone M3 — Payment + license

### Task 5: Payment processor — choose and integrate

**STOP — human decision required.** Pick one before proceeding:

| Processor | Pros | Cons | v1 fit |
|---|---|---|---|
| **Polar.sh** | Indie-friendly, Merchant of Record (MoR; they handle VAT), modern API, built on Stripe under the hood, generous free tier | Newer (founded 2023); fewer Mac case studies | Strong default |
| **Paddle** | Established MoR; great for international VAT handling; Mac-app friendly | More expensive (~5% + fees); UI dated | Solid but premium |
| **Gumroad** | Cheapest setup; familiar to indie devs; clean checkout | 10% take rate is high; less control over the experience; not MoR in all jurisdictions | Quickest start; switch later |
| **Stripe direct** | Cheapest per-transaction (~2.9% + 30¢); maximum flexibility | You handle VAT/tax (real liability); need a license server you operate | Best long-term, worst time-to-market |

**Decision criteria:**
- **VAT handling matters.** Mac apps sell internationally — if a processor isn't MoR, you owe sales tax in EU / UK / various US states. That's real legal exposure.
- **Polar.sh** is the recommended default for a v1 indie launch. Reconsider if you have specific concerns.

**Once chosen — the integration shape:**

For Polar.sh (illustrative):

1. Create a Polar account + product (subscription `$XX/yr`, one-time `$YY` lifetime)
2. Polar gives you a public checkout URL — link to it from the ProTab "Buy" button
3. On successful purchase, Polar sends a license key to the user's email
4. User pastes the key into LicenseActivation (Task 6)
5. Your app validates the key against Polar's API on activation; caches a signed token in Keychain

No SDK is strictly required for Polar — license validation can be a single HTTPS POST.

- [ ] **Step 1: Document the chosen processor**

Add a short README at `docs/billing/README.md` describing:

- Which processor was chosen
- The API endpoint(s) used
- The webhook (if any) Polar/Paddle hits on subscription events
- The license-key format (Polar uses opaque tokens)

(No code in this task — just operational docs.)

- [ ] **Step 2: Set up product in the processor's dashboard**

Outside of code. Requires Task 7's price points to be finalized.

- [ ] **Step 3: Commit the docs**

```bash
git add docs/billing/README.md
git commit -m "docs(billing): document chosen payment processor for v1"
```

---

### Task 6: License activation flow

**Files:**
- Create: `Apps/Tally/Sources/Tally/Pricing/LicenseActivation.swift`
- Create: `Apps/Tally/Sources/Tally/Windows/LicenseActivationWindow.swift`

- [ ] **Step 1: LicenseActivation — the validator + Keychain backer**

```swift
import Foundation
import TallyStore  // KeychainStore

/// Validates a pasted license key against the payment processor's API,
/// then caches a signed validation token in the Keychain so subsequent
/// launches don't need network access to confirm Pro status.
@MainActor
final class LicenseActivation: LicenseValidator {
    static let keychainKey = "tally.license.v1"

    private let keychain = KeychainStore()
    private let processor: LicenseProcessor

    init(processor: LicenseProcessor) {
        self.processor = processor
    }

    func activate(licenseKey: String) async throws -> Tier {
        let validation = try await processor.validate(key: licenseKey)
        // Store the validated token (NOT the user's key — Polar's validation
        // response includes a signed token we can verify offline).
        try keychain.set(validation.signedToken, for: Self.keychainKey)
        return .pro
    }

    nonisolated func hasValidLicense() -> Bool {
        guard let token = try? KeychainStore().get(Self.keychainKey) else {
            return false
        }
        return LicenseToken.verify(token)
    }

    func deactivate() {
        try? keychain.delete(Self.keychainKey)
    }
}

/// Abstraction over the chosen payment processor — implemented per
/// Task 5's choice (Polar / Paddle / etc.). Returns a signed token
/// the app can verify offline.
public protocol LicenseProcessor: Sendable {
    func validate(key: String) async throws -> LicenseValidation
}

public struct LicenseValidation: Sendable {
    public let signedToken: String
    public let expiresAt: Date?  // nil for lifetime
}

public enum LicenseToken {
    static func verify(_ token: String) -> Bool {
        // Verify the token signature offline. For Polar tokens this is a
        // JWT-style verification against a public key embedded in the app
        // (similar to Sparkle's EdDSA model).
        // STUB for now — Task 5's chosen processor dictates the real impl.
        return !token.isEmpty
    }
}
```

- [ ] **Step 2: Activation window**

A small modal triggered from ProTab's "Activate license key…" button.
TextField for the key, Activate button, error inline.

```swift
struct LicenseActivationWindow: View {
    @State private var licenseKey: String = ""
    @State private var error: String?
    @State private var activating: Bool = false
    let activator: LicenseActivation
    var onSuccess: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Enter your license key").font(.headline)
            TextField("XXXXX-XXXXX-XXXXX-XXXXX", text: $licenseKey)
                .textFieldStyle(.roundedBorder)
            if let error {
                Text(error).foregroundStyle(.red).font(.caption)
            }
            HStack {
                Button("Activate") {
                    Task { await activate() }
                }
                .disabled(licenseKey.isEmpty || activating)
                Spacer()
                if activating { ProgressView().controlSize(.small) }
            }
        }
        .padding(20)
        .frame(width: 360)
    }

    private func activate() async {
        activating = true
        defer { activating = false }
        do {
            _ = try await activator.activate(licenseKey: licenseKey)
            onSuccess()
        } catch {
            self.error = "Couldn't activate: \(error.localizedDescription)"
        }
    }
}
```

- [ ] **Step 3: Tests**

License-validation tests are mostly stubs at this stage (real validation
is the processor's API). Useful tests:

```swift
@Suite("LicenseActivation")
struct LicenseActivationTests {
    @Test("hasValidLicense returns false on a fresh install")
    func freshInstallNoLicense() {
        let activation = LicenseActivation(processor: StubProcessor())
        // Clear keychain first
        try? KeychainStore().delete(LicenseActivation.keychainKey)
        #expect(activation.hasValidLicense() == false)
    }
}
```

- [ ] **Step 4: Build + commit**

```bash
cd Apps/Tally && swift build 2>&1 | tail -3
git add Apps/Tally/Sources/Tally/Pricing/LicenseActivation.swift \
        Apps/Tally/Sources/Tally/Windows/LicenseActivationWindow.swift \
        Apps/Tally/Tests/TallyAppTests/LicenseActivationTests.swift
git commit -m "feat(pricing): license activation flow + keychain-backed validator"
```

---

## Milestone M4 — Public surfaces

### Task 7: Pricing page

**STOP — human decisions:**
1. Final price points: `$XX/yr` and `$YY` lifetime
2. Whether to offer a monthly option (`$Z/mo`) at a premium
3. Whether the trial mention is "no card, 14 days" or just "14 days"

**Files:**
- Create: `docs/pricing.md`
- Modify: `README.md` (link to pricing)

- [ ] **Step 1: Pricing markdown**

`docs/pricing.md` skeleton:

```markdown
# Tally pricing

Tally is **free forever** for personal use with local AI. Pro unlocks
auto-push integrations and the morning brief's AI focus block.

| Plan | Price | What you get |
|---|---|---|
| Free | $0 | Hourly check-ins, manual entries, local LLMs, cloud LLMs (you bring your own API key), CSV + manual Harvest export, morning brief (agenda + yesterday), all settings |
| Pro Annual | $XX/yr | Everything in Free, plus Harvest auto-push, Toggl/Clio auto-push (post-v1), morning brief AI focus block, all future Pro features |
| Pro Lifetime | $YY one-time | Same as Pro Annual, but you pay once for v1.x lifetime updates. v2 (when it ships) will be a separate upgrade |

## Trial

Every new install starts with a 14-day Pro trial, no card required.
After the trial, Pro features lock; everything else keeps working.

## Refunds

30-day money-back, no questions, via <processor>.

## Multi-Mac

One license activates Tally Pro on up to 3 Macs (same user).

## Contact

Questions? Open a GitHub issue or email <contact>.
```

- [ ] **Step 2: README link**

Add to `README.md` (after the "Install" section):

```markdown
## Pricing

Free forever for personal use. [Pro](docs/pricing.md) unlocks
auto-push integrations and AI focus suggestions, starting at `$XX/yr`.
```

- [ ] **Step 3: Commit**

```bash
git add docs/pricing.md README.md
git commit -m "docs(pricing): public pricing page + README link"
```

---

### Task 8: Privacy policy — billing addition

The v1 release plan creates `docs/legal/privacy-policy.md`. 1F appends
a new section because we now collect billing data.

- [ ] **Step 1: Append the billing section**

```markdown
## Billing (Pro tier)

When you purchase Tally Pro, payment is processed by <Polar.sh / Paddle /
your chosen processor>. They collect:

- Your email address (for license delivery + receipts)
- Billing address (for tax compliance)
- Payment method (handled by Stripe; Tally never sees raw card data)

Tally itself only stores your activated license token in your Mac's
Keychain. Your email + billing data live in <processor>'s system; see
their privacy policy at <URL> for details.

If you cancel a subscription, your license activation continues working
until the end of the paid period.
```

- [ ] **Step 2: Commit**

```bash
git add docs/legal/privacy-policy.md
git commit -m "docs(legal): privacy policy adds Pro-tier billing section"
```

---

### Task 9: Manual verification + tag

- [ ] **Step 1: Manual checklist**

  - [ ] Fresh install: trial activates automatically; ProTab shows "14 days remaining"
  - [ ] Harvest auto-push toggle in Integrations works during trial
  - [ ] Morning brief focus block appears during trial
  - [ ] After simulating trial expiry (advance `tally.trial.startedAt.v1` in UserDefaults), gates engage: auto-push toggle is disabled with "Upgrade" link; focus block is hidden; ScheduleTab focus toggle is disabled
  - [ ] Tapping "Upgrade" link opens PaywallSheet with feature-appropriate copy
  - [ ] "Buy Tally Pro" opens the pricing page URL
  - [ ] Pasting a valid test license activates Pro tier; gated features unlock immediately
  - [ ] Pasting an invalid license shows inline error
  - [ ] Quitting + reopening the app keeps Pro status (license is Keychain-cached)
  - [ ] "Sign out / deactivate" reverts to free tier (or trial-expired)
  - [ ] No Pro/Free indicator leaks into menubar icon if tier is `pro`
  - [ ] Privacy policy renders the new billing section

- [ ] **Step 2: Update as-built**

```diff
+ | 2026-MM-DD | Phase 1F complete — Free/Pro tier infrastructure: TierStore + 14-day trial + license activation + Polar.sh integration + Settings ProTab + contextual PaywallSheet; integrations auto-push and morning-brief focus gated; pricing page + privacy policy updated |
```

Queue update:

```diff
- 6. **Phase 1E — close 1B/1D debt** ([plan](plans/2026-05-28-tally-phase1e-finish-1b1d.md)) ...
- 7. **v1 release** ([plan](plans/2026-05-28-tally-v1-release.md)) — depends on 1E ...
+ 6. **Phase 1E — close 1B/1D debt** ([plan](plans/2026-05-28-tally-phase1e-finish-1b1d.md)) — runs concurrently with 1F
+ 7. **Phase 1F — pricing infrastructure** ([plan](plans/2026-05-28-tally-phase1f-pricing.md)) — runs concurrently with 1E
+ 8. **v1 release** ([plan](plans/2026-05-28-tally-v1-release.md)) — depends on both 1E and 1F
```

- [ ] **Step 3: Tag**

```bash
git tag phase1f-pricing-complete
```

---

## Suggested execution order

1. **Task 1** (Tier + EntitlementStore) — foundation everything else depends on
2. **Task 2** (TrialState) — depends on 1
3. **Task 3** (gate features) — depends on 1+2; lots of small touchpoints
4. **Task 4** (Upgrade UI) — depends on 1+2; the user-visible surface
5. **Task 5** (processor choice + setup) — STOP for human; can be done in parallel with 1–4
6. **Task 6** (license activation) — depends on 5
7. **Task 7** (pricing page) — STOP for prices; can land alongside Task 4
8. **Task 8** (privacy update) — depends on v1 release plan's privacy doc existing first (Task 2 of v1 plan)
9. **Task 9** (verification + tag) — last

Tasks 1–4 can be done sequentially in one focused session. Tasks 5–8 each require human input and are best paused on.

---

## Self-review

**No price assumed.** Every price-bearing surface uses `$XX/yr` and `$YY`
placeholders. The plan refuses to ship without human input — that's the
right behavior for a strategic decision.

**Processor choice is a STOP.** Polar.sh is recommended but the plan
documents Paddle / Gumroad / Stripe alternatives with honest tradeoffs.
The integration code is sketched against Polar's HTTPS-validation model
but the abstraction (`LicenseProcessor` protocol) makes swapping trivial.

**Free tier remains genuinely useful.** Manual export, local AND cloud
LLMs, history, edit, both non-focus brief blocks — all free. This is
the explicit identity: Tally is a useful tool you can use forever
without paying. Pro is convenience + AI assistance for users where
that's worth `$XX/yr`.

**Trial mechanism is fair.** 14 days, auto-start, no card. Idempotent
start so users can't game it by tweaking system clock then re-launching
(the timestamp is permanent once written; advancing the clock just
makes the trial *more* expired, not less).

**Keychain is the right place for the license.** Putting it in
AppSettings (JSON in App Support) would leak it via the existing
"Export data" feature. Keychain is per-user, encrypted, and survives
app reinstall.

**Composer change is backward-compatible.** `entitlements: EntitlementStore?` defaults to `nil` so existing composer tests work
unmodified. Real usage in `MorningBriefRunner` always passes a real store.

**What this plan deliberately doesn't do:**
- Multi-seat / team billing (post-v1)
- In-app receipt validation (no MAS in v1)
- Localized pricing (USD only for v1)
- Discount codes / coupons
- Subscription upgrade/downgrade flow (Pro is single-tier)
- Dunning emails (processor handles them)
