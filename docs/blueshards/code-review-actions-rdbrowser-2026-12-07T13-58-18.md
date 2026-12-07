# Review Actions: RD Browser
*Generated: 2026-12-07T13-58-18 · Source: docs/review-reports/code-review-rdbrowser-2026-12-07.md*

## Overview
RD Browser is a Windows tray search bar for RD folders, protocols and client projects on the NAS. This remediation covers 1 High code finding (update without a way back) in the self-update section of `RD_Bar.ps1`, plus 1 High action carried over from 2026-12-01 that is done on the NAS, not in code.

## Components

### Self-update
**File:** `RD_Bar.ps1` (lines 211–232, plus the end of start-up around lines 1560–1584)
**Role:** at each start, adopts the shared `RD_Bar.ps1` from the NAS if it differs and has no syntax errors.

**Fixes required:**
- 🟠 **A new version that fails while starting breaks every PC, with no way back** (`RD_Bar.ps1:211`): before replacing the local copy, keep it as `RD_Bar.previous.ps1`; after the window and tray icon are built, write a "started OK" marker for the current file's fingerprint; at start, if the current file was adopted but never left the marker, restore `RD_Bar.previous.ps1`, restart it, and show a message near the clock saying the update was undone.

**Acceptance criteria:**
- A shared file with a deliberate runtime error (e.g. an invalid XAML property) leaves the PC on the previous version after one restart, with a message near the clock.
- A valid new version is adopted as before, and `RD_Bar.previous.ps1` holds the version it replaced.
- A version that was undone is not adopted again until the shared file changes.

### NAS permissions (no code)
**File:** shared RD Browser folder on the NAS
**Role:** source of every PC's program and settings.

**Fixes required:**
- 🟠 **Write access = code on every PC** (carried over from 2026-12-01, finding 2): restrict write access to one or two maintainers; everyone else read-only.

**Acceptance criteria:**
- A non-maintainer account cannot create or modify files in the RD Browser folder.

---

## Integration Points
- The fallback must run **before** the single-instance lock and the window are created, in the same place as the current self-update, so a broken new version cannot prevent it.
- The "started OK" marker must be written only after the XAML window has been built and the tray icon shown; that is the point after which most runtime failures would already have happened.

## Design Decisions
- Keep the update as a single file (`RD_Bar.ps1`); the fallback adds only local files in `%LOCALAPPDATA%\RD_Browser` (`RD_Bar.previous.ps1`, a marker), never on the NAS.
- No new message window: reuse the existing tray balloon used for "mise à jour non appliquée".

## Implementation Notes
- Cannot be tested in this container (no PowerShell/Windows); test on one PC with a deliberately broken shared copy.
- Medium findings deferred from this remediation: one "mode" value instead of many switches (#2); one large script (#3); shared card design (#4); recent item may come back as a list (#7); NAS read for numbers that do not exist (#8, with comment fix #6).
- Full finding detail in: `docs/review-reports/code-review-rdbrowser-2026-12-07.md`
