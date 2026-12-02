# Phase 0 baseline

- Captured: `2026-12-02T12:39:04.181967+00:00`
- Host: `MacBook-Pro-de-LEANDRO` (Darwin/arm64)
- Swift: `swift-driver version: 1.168.6 Apple Swift version 6.4.2 (swiftlang-6.4.2.1.9 clang-2100.4.1.1)`
- Build: **release** binaries (`SpikeHello`, `HummingbirdHello`, `VaporHello`)
- Load: oha `-z 8s -c 50` on `GET /hello` (median of 2 runs after 3s warmup)
- Gate: [ADR-010](../../adr/ADR-010-gate-0-diferencial.md) — pursue **performance + ergonomics**

| Framework | req/s (median) | p50 (ms) | p99 (ms) |
| --------- | -------------: | -------: | -------: |
| nestwift | 138466 | 0.171 | 3.553 |
| hummingbird | 120386 | 0.193 | 4.333 |
| vapor | 61972 | 0.654 | 2.827 |

These numbers are a **developer-machine snapshot**, not a public SLA. Re-run on CI/self-hosted hardware before quoting externally.

Raw oha payloads: [`phase-0-raw.json`](phase-0-raw.json).

Reproduce:

```bash
# defaults: DURATION=15s RUNS=3 CONNECTIONS=50
./Scripts/run-baseline.sh
```

