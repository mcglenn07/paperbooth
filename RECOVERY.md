# Paperbooth: Recovery

Last updated: 2026-12-23

## Current state
Version 0.6.6 (2026-12-23, released on GitHub): optional blocking of the volume change from selfie remotes, through an event tap that needs Accessibility permission. Self-test passes. Glenn confirmed with the real remote that the volume popup is gone.

Version 0.6.5 (2026-12-22, released on GitHub): Volume Up works as the shutter for Bluetooth selfie remotes. Glenn confirmed it with the real SelfieCom remote on 2026-12-22. It first did nothing; it worked after Volume Up was exempted from the text-field check (likely cause: the Event title field had the cursor).

Version 0.6.4 (2026-12-18): faint "MGT" mark at the bottom right of every sheet, and "Paperbooth by MGT" in each JPEG's Software metadata. Self-test passes (new notice check). Not yet test-printed: the MGT mark sits 3 mm from the right and bottom edges so a borderless print (1 to 2 mm trim per edge) should keep it. Confirm on the first test print.

Works (verified 2026-10-31):
- `./build.sh` builds `build/Paperbooth.app`.
- `--self-test` passes all seven groups: rendering and export, finished-sheets folder, mirror and filenames, Guest View rendering, finished-sheet review, Manual mode and the Space trigger, and the original sheet checks.

Features since 0.1: calibrated templates, finished-sheets folder, Guest View on an extended display, Manual capture mode with a Space or clicker trigger. Version history is in `README.md`.

Not tested by Claude:
- Capture from a real iPhone through Continuity Camera.
- Guest View on a real second monitor, including unplug and reconnect.
- A clicker mapped to Space.
- A physical 6 × 4 print.

TBD: whether Glenn has run any of these at an event. Record results here.

## Next steps
1. Build v0.7.0 (self-service core): milestone 1 in `docs/PLAN-v0.7.md`. Settle its open questions first.
2. Run the hardware checklist in `README.md` ("Before an event") and write the results under Current state.
3. Make one test print on the intended printer with 4 × 6 paper, landscape, borderless if supported. Silent printing (v0.7.1) depends on this.
4. Each new version: build, run the self-test, package `build/Paperbooth-<version>/` (app, `How to install.txt`, `User Guide.md`), zip with `ditto -c -k --norsrc --noextattr --keepParent`, then `gh release create v<version> <zip> --target main`. First release: v0.6.4 (2026-12-18).

## How to get running from zero
```sh
git clone https://github.com/mcglenn07/paperbooth.git
cd paperbooth
./build.sh
open build/Paperbooth.app
```
No environment variables or secrets.

## How to verify
```sh
build/Paperbooth.app/Contents/MacOS/Paperbooth --self-test /tmp/Paperbooth-tests
```
Passing output is seven lines starting with `PASS:` and exit code 0. A failure prints `FAILED: <error>` and exits 1.

Manual check without a camera: open the app, click **Import 3 photos…**, choose three images, and confirm they land in filename order.

## Known issues
- Three crash reports on 2026-10-27 between 21:05 and 21:09, during the Codex build (`~/Library/Logs/DiagnosticReports/Paperbooth-2026-10-27-*.ips`). All are SIGABRT in `HIServices _RegisterApplication` at AppKit startup, before any Paperbooth code ran. Likely cause: launched from a sandbox without window-server access. Not reproduced since. Unverified.
- Artwork and template files are remembered by absolute path. Moving or deleting them means they will not reload on next launch. A template's overlay, `.layout.json`, and base image must stay in one folder.
- Session photos live in memory until saved. Quitting or a crash before saving loses them. The quit guard warns about unsaved sessions.
- Printer drivers can override paper size and margins. Test print before every new printer.
- Manual-mode Space only works while a Paperbooth window is active. If another app takes focus, the clicker stops triggering.
- Accessibility permission is tied to the exact build because the app is ad-hoc signed. After a rebuild or update, System Settings can show Paperbooth as on while it has no effect: remove it with the minus button and allow it again.

## If something is lost or broken
- Backups / copies: GitHub `mcglenn07/paperbooth` (`main`). Codex's working copy, including a prebuilt `Paperbooth.app`, `Paperbooth.zip`, and the event templates, is in `~/Documents/Codex/2026-10-27/do-y/outputs/`.
- Roll back: `git log`, then `git revert <commit>`, or `git checkout <commit> -- <file>`.
- Reset app settings: `defaults delete local.paperbooth.mac`.
- Secrets: none used.

## Last session
2026-11-01: Code audit. Fixed: Setup could open mid-capture through the Guest View button; Import 3 photos auto-saved test sheets into the finished sheets folder; Setup let you pick title or background art a template never draws; whitespace-only titles rendered blank; the self-test failed when rerun into the same folder. Open from the audit: photos may be captured below the camera's max resolution (`maxPhotoDimensions` never set; needs an iPhone to confirm), and Space gives no feedback when the camera is off.

2026-12-08: A first v0.6.0 mirrored the preview camera connection and Center Stage stopped working. A second v0.6.0 (on-screen flip plus a saved-photo mirror setting) was reverted the same day, mostly amid confusion over macOS menus: the macOS Video Effects preview is always mirrored by macOS, and its Center Stage switch can look stale until the menu is reopened. Neither is Paperbooth.
2026-12-12: v0.6.1. **Mirror the live preview** flips only what is drawn on screen; photos are always captured and saved unmirrored, and no camera connection is mirrored. Self-test checks the preview flip. Not yet checked with the iPhone: Center Stage and zoom from Video Effects while the preview is mirrored.
2026-12-13: Planned v0.7 self-service mode (`docs/PLAN-v0.7.md`): kiosk lock with PIN, auto-reset, silent print, camera auto-recovery, raised-hand start, two-fist digital zoom. Checked the SDK: macOS has no camera zoom API, Vision hand and body pose are available. No code written.
2026-12-13: v0.6.2. A Desktop cleanup deleted the frame's `.layout.json`; at next launch Paperbooth silently fell back to the standard grid and two sheets had paper-coloured bars in the photo openings. Now an orange warning names the missing file (main window and Setup). Self-test covers it. Event files moved to `~/Documents/Paperbooth/` (Frames, and per event: Finished Sheets, Sessions); app settings point there.
2026-12-14: v0.6.3. Glenn's PowerPoint clicker as the shutter: arrow keys and Page Up/Down now trigger like Space (`SpaceTrigger.triggerKeyCodes`). Self-test checks the key set. Not yet tested with the physical clicker.
2026-12-23: v0.6.6. Optional event tap stops selfie remotes from raising the volume (Setup button, Accessibility permission). Built and self-tested; confirmed by Glenn with the remote and released. The Accessibility list on his Mac had no plus button; the Setup button is how the app gets into that list.
