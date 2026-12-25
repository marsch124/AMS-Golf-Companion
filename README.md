# AMS Golf Companion

A golf scorecard for iPhone, with iPad and Mac for looking at rounds afterwards. One native SwiftUI app.

- `Core/` — the rules (GolfCore): course handicap, strokes per hole, Stableford points, merging, bringing rounds in. Tested with `swift test --package-path Core`.
- `App/` — the screens and the iCloud storage.
- `UITests/` — one screen test.
- `Docs/SPEC.md` — the written specification.
- `Tools/` — icon, release and TestFlight-notes scripts.

Build: `xcodegen generate`, then open `AMSGolfCompanion.xcodeproj`.

Everything in this repository is invented: no real courses, rounds or handicaps.
