# Tally performance baselines

Recorded during Phase 1E (2026-07-31) on a MacBook Pro (Apple Silicon).

**Build:** `./scripts/build-app.sh release` · identity `Tally Dev`  
**Method:** Launch app, wait ~8s, sample with `ps` + `footprint`. Not a full 5‑minute Instruments idle session.

## Targets (from Phase 1E plan)

| Metric | Target | Measured (launch+settle) | Status |
|--------|--------|--------------------------|--------|
| Idle CPU | &lt;1% median | 2.7–5.3% shortly after launch | ⚠️ Needs longer idle sample in Instruments |
| Idle RSS (`ps`) | &lt;100 MB | ~95–99 MB | ✅ borderline pass |
| Memory footprint | — | **33 MB** (`footprint`) | ✅ healthy |
| Check-in → suggestions (local LLM) | &lt;300 ms median | *not measured* | ⏳ needs scripted local-LLM run |
| Energy Impact (idle) | Low | *not measured* | ⏳ Instruments Energy Log |

## Notes

- RSS from `ps` includes shared pages; **footprint (33 MB)** is the better pressure signal and is well under budget.
- CPU was still settling (observers starting, calendar access, scheduler arm). Re-run with Activity Monitor / Instruments after 5 minutes of untouched idle before treating CPU as a regression.
- Check-in latency depends on provider (Foundation Models vs Ollama vs cloud). Capture separately when validating AI settings.

## How to re-measure

```bash
./scripts/build-app.sh release
killall Tally 2>/dev/null; open Apps/Tally/build/Tally.app
# wait 5 minutes idle, then:
pgrep -x Tally | xargs -I{} footprint {}
ps -p $(pgrep -x Tally) -o rss=,%cpu=
```
