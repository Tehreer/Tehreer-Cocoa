---
name: cocoa-core-sync
description: Update Tehreer-Cocoa after the Tehreer Core API changed. Use when Core headers (Headers/Tehreer) changed or the Libraries/TehreerCore submodule has to move to a newer Core commit, to bump the submodule, let the compiler find broken call sites, run the TR_PUBLIC coverage check and adopt new Core capabilities. Writing the Swift wrappers themselves is covered by Documentation/Bridging.md and Documentation/TextLayout.md.
---

# Update the wrapper after a Core change

Repo rules (principles, style, build, tests, commits) are in `AGENTS.md`; wrapper conventions are in `Documentation/Bridging.md` and `Documentation/TextLayout.md`.

1. `git -C Libraries/TehreerCore fetch origin`, then `git -C Libraries/TehreerCore diff <old>..<new> -- Headers/Tehreer`; read the Doxygen of each change (ownership, ranges, `stop`).
2. Move the submodule (a Core commit that is not pushed is not on GitHub, so it has to be fetched from the repository that has it):
   ```bash
   git -C Libraries/TehreerCore checkout <sha>
   ```
   Core changes are made and tested in the Core repo, never in the submodule copy.
3. Build and let the compiler find call sites:
   ```bash
   xcodebuild build -scheme TehreerCocoa -destination 'generic/platform=iOS Simulator' -derivedDataPath <scratch>
   ```
   (`swift build` fails on macOS: no UIKit.) Fix bridging files first, then wrappers, then views, tests, Demo.
4. **Coverage check.** List `TR_PUBLIC` functions and the ones never used in Swift:
   ```bash
   for f in Libraries/TehreerCore/Headers/Tehreer/TR*.h; do grep TR_PUBLIC $f | grep -oE 'TR[A-Za-z0-9]+\(' | tr -d '(' | sort -u | while read fn; do grep -rqw --include='*.swift' $fn Source Tests || echo "$(basename $f .h): $fn"; done; done
   ```
   What remains must be deliberate (Retain/Release pairs, getters of what the wrapper keeps as a Swift object or never asks back, `TRReplacementComputeRoom`, `TRSheenBidi`, `TRVersion`).
5. **Adopt, don't just port**: delete wrapper logic Core now owns; expose new Core capabilities with Swift names; run `cocoa-android-parity`, and update the affected skill or `AGENTS.md` when a rule changes.
6. Zero warnings from `Source/`; then tests and Demo (see "Build, test and commit" in `AGENTS.md`).
7. Commit as `AGENTS.md` says.
