# Paperbooth: Recovery

Last updated: 2026-12-08

## Current state
Version 0.6.0.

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
1. Run the hardware checklist in `README.md` ("Before an event") and write the results under Current state.
2. Make one test print on the intended printer with 4 × 6 paper, landscape, borderless if supported.
3. TBD: decide whether to publish a downloadable build (GitHub release with a zipped app).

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
- An artwork or overlay file edited on disk is not reloaded while the app runs. Quit and reopen Paperbooth (or choose the file again) after replacing it.
- Manual-mode Space only works while a Paperbooth window is active. If another app takes focus, the clicker stops triggering.

## If something is lost or broken
- Backups / copies: GitHub `mcglenn07/paperbooth` (`main`). Codex's working copy, including a prebuilt `Paperbooth.app`, `Paperbooth.zip`, and the event templates, is in `~/Documents/Codex/2026-10-27/do-y/outputs/`.
- Roll back: `git log`, then `git revert <commit>`, or `git checkout <commit> -- <file>`.
- Reset app settings: `defaults delete local.paperbooth.mac`.
- Secrets: none used.

## Last session
2026-11-01: Code audit. Fixed: Setup could open mid-capture through the Guest View button; Import 3 photos auto-saved test sheets into the finished sheets folder; Setup let you pick title or background art a template never draws; whitespace-only titles rendered blank; the self-test failed when rerun into the same folder. Open from the audit: photos may be captured below the camera's max resolution (`maxPhotoDimensions` never set; needs an iPhone to confirm), and Space gives no feedback when the camera is off.

2026-12-08: Built a calibrated template for the Primary Christmas event (kept outside the repo, in the Codex outputs folder `Primary Christmas/`). Cut the window openings into the near-white edge fringe so no white line shows between the gold frame and the photos. Found that a replaced overlay file stays cached until the app restarts.
2026-12-08: v0.6.0 splits the mirror setting. `mirrorPhotos` now controls only the live preview, flipped on screen; new `mirrorOutput` flips saved photos in software and defaults to the old `mirrorPhotos` value. No AVFoundation connection is mirrored any more, because an earlier attempt that mirrored the preview connection broke Center Stage. Self-test covers persistence, legacy carry-over, the software flip, and that capture uses the output flag. Not yet checked with a real iPhone capture.
