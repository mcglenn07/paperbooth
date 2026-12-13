# Plan: v0.7 Self-service mode

Status: planned 2026-12-13. Nothing built yet.

## Goal
Glenn can set up the booth and walk away. Guests start, pose, and finish on their own; sheets save (and optionally print) without anyone at the Mac.

## Milestones
Ship each as its own version, with self-tests, before starting the next.

| # | Version | Scope | Est. sessions |
|---|---------|-------|---------------|
| 0 | (docs) | This plan, CONTEXT.md and RECOVERY.md updated | done |
| 1 | 0.7.0 | Self-service core: kiosk lock, PIN, auto-reset, idle screen | 1 to 2 |
| 2 | 0.7.1 | Silent printing to a saved printer | 1, plus a real print test |
| 3 | 0.7.2 | Camera auto-recovery | 1 |
| 4 | 0.7.3 | Raised-hand start | 1 to 2 |
| 5 | 0.7.4 | Two-fist zoom | 2 to 3 |

### 1. Self-service core (0.7.0)
- **Self-service mode** switch in Setup. Off by default.
- On: full screen, and `NSApplication.presentationOptions` hides the Dock and menu bar and disables app switching, Force Quit, and log out.
- A 4-digit **PIN** opens Setup or leaves self-service mode. ⌘Q and the Setup button are blocked without it.
- **Auto-reset:** after a sheet is saved, return to the camera after N seconds (default 20, Setup stepper). Unsaved sheets are never discarded silently; if a save fails, stay on the sheet and show "Please find the host".
- **Idle screen** on Guest View and the main window: "Press the button to start" (and, from 0.7.3, "or raise your hand").
- The kiosk keeps the Paperbooth window active, which fixes the known issue that Space stops working when another app takes focus.
- Self-tests: auto-reset timing with an injected clock, PIN gate, failed save never resets.

### 2. Silent printing (0.7.1)
- Setup: **Print automatically** switch plus a saved printer name and copy count.
- `NSPrintOperation` with `showsPrintPanel = false` and `showsProgressPanel = false`.
- Printer errors show a host-facing message; saving still happens.
- Needs a real print on Glenn's printer before shipping. Driver paper-size overrides are a known risk.

### 3. Camera auto-recovery (0.7.2)
- Remember the chosen camera's `uniqueID`. On `AVCaptureDevice.wasDisconnected`, show "Be right back" on Guest View and keep the photos already taken.
- On `wasConnected` with the same `uniqueID`, reselect it and restart the session without a click.
- Needs an iPhone test: unplug or walk away, then reconnect.

### 4. Raised-hand start (0.7.3)
- Vision `VNDetectHumanBodyPoseRequest` on the existing Guest View video frames, downscaled to about 640 px, about 8 frames a second, on its own queue.
- Trigger: a wrist above the nose for 1.0 s, joint confidence at least 0.3, and the hand open (from `VNDetectHumanHandPoseRequest` near that wrist). The open-hand rule keeps it apart from the fist gesture.
- Acts exactly like Space in Manual mode. Ignored while a countdown or capture runs (pattern from MemeGamer/ar-emoji-photo-booth). 2 s cooldown after each shot.
- Guests see a lime ring fill around the detected hand while they hold it up.
- Setup switch, off by default.
- Self-tests: the trigger rule on synthetic joint positions (held, too short, low confidence, during countdown).

### 5. Two-fist zoom (0.7.4)
- **Gesture:** both hands closed into fists for 0.5 s "grabs" the frame. Moving the fists apart zooms in, together zooms out (same direction as pinch-to-zoom). Opening either hand lets go.
- **Fist rule:** from `VNDetectHumanHandPoseRequest` (`maximumHandCount = 2`), a hand is a fist when each fingertip is closer to the wrist than its MCP knuckle is (times about 1.1). Rule-based, no training data. A Create ML hand pose classifier (as in Haeuncs/HandPoseClassifier) is the fallback if rules prove unreliable.
- **Zoom is digital:** macOS does not let apps set camera zoom (`AVCaptureDevice.videoZoomFactor` is unavailable on macOS; checked in the macOS 27.2 SDK). Paperbooth crops the centre of the preview and of each still photo instead. Range 1.0× to 2.0×. iPhone stills are far larger than an 800 × 500 cell, so 2× still prints sharp. Confirm the still size first (see the audit note on `maxPhotoDimensions`).
- Only works before the countdown starts. Resets to 1.0× on Next guests.
- **Distance risk:** hand pose is less reliable when hands are small in the frame (guests 2 to 3 m away). Plan: find wrists with body pose, then run hand pose with `regionOfInterest` around each wrist on the full-size frame. Test at real distance before shipping. Fallback: both fists held up cycles fixed steps (1×, 1.5×, 2×).
- **Center Stage** keeps reframing on its own, which fights a manual zoom. Paperbooth cannot switch it off while macOS is in user control mode. The Setup note will say to turn Center Stage off when gesture zoom is on.
- Self-tests: fist rule on synthetic hands, zoom from fist distance, crop math on a test image, zoom blocked during countdown.

## Open questions
- Should the PIN be required, or is a hidden shortcut enough? Default: PIN.
- Should auto-print default to on when self-service mode is on? Default: off.
- Does zoom centre on the middle of the frame or between the fists? Default: middle of the frame.

## Prior art checked (2026-12-13)
- MemeGamer/ar-emoji-photo-booth (browser, MediaPipe): raise a hand above the head to start a 3-2-1 countdown; re-raising during a countdown is ignored; hand feedback drawn on the wrist.
- iskochergin/PhotoBooth (Python): fist, thumbs up, and rock gestures each trigger a photo.
- Haeuncs/HandPoseClassifier: Create ML + Vision classifier for fist, peace, and open hand.
- r4ghu/iOS-Vision-HandPose: Vision hand joints drawn live.
None is a native macOS booth; the Vision APIs are the same ones Paperbooth would use.
