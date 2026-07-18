# Native Camera App — Design Spec

Date: 2026-07-17
Status: Approved

## Purpose

A native GTK4/libadwaita camera app for the Getac V110 G3 (Ubuntu 26.04,
GNOME), modeled loosely on the iPad Camera app: live preview, switch between
the device's two built-in cameras with a keystroke or button, and snap a
photo to `~/Pictures`. Written to be easy to extend — the near-term planned
addition is QR-code detection that surfaces a clickable link.

## Background / Constraints

- The device exposes two capture-capable V4L2 cameras (plus two
  non-capture metadata nodes, typical of UVC device splits). Which physical
  camera maps to which device node isn't known ahead of time and will be
  confirmed by eye on first run — the app must not hardcode this mapping.
- `ffmpeg` and a Go+Bubbletea TUI stack are already used elsewhere in this
  user's projects, but this app is explicitly a **native GUI app**, not a
  terminal app. The user is tired of Electron-style apps and wants something
  that looks and feels native on GNOME.
- A closed-source snap (`simple-camera-app`, "Proprietary" license) was
  found in the Snap Store as a rough model of the desired scope, but its
  source isn't available to fork. This spec is an original design inspired
  by its scope (live preview, pick a camera, snap a shot — no editing suite,
  no accounts), not a derivative of its code.
- Personal, single-user, non-sandboxed app — no Flatpak packaging or
  portal-mediated camera access required for v1.

## Out of Scope (v1)

- Video recording.
- QR/barcode detection (explicitly deferred, but the architecture below
  should not preclude adding it later).
- Any editing, filters, multi-shot/burst, or cloud/account features.

## Architecture & Stack

- **Language/UI toolkit:** Vala + GTK4 + libadwaita. This matches the
  idiomatic stack used by native GNOME apps (including GNOME's own
  Snapshot/Cameras app) and compiles to a small, fast, native binary.
- **Build system:** Meson, the standard toolchain for Vala/GNOME apps.
- **Media pipeline:** GStreamer, used for both live preview and photo
  capture — no need for a separate tool like `ffmpeg` inside the app.
- **Packaging:** Local build and install only (no Flatpak/portal for v1).
  Installs:
  - A binary named `cam` on `PATH`, so it can be launched from a terminal
    by typing `cam`.
  - A `.desktop` entry, so the app also shows up in the GNOME app grid like
    a normal installed application.

## Camera Discovery & Switching

- At startup, enumerate `/dev/video*` and keep only devices reporting V4L2
  capture capability (skip the metadata-only nodes). Do not hardcode device
  paths — node numbers can shift across reboots/kernel updates.
- Label discovered cameras "Camera 1", "Camera 2", ... in enumeration
  order. No attempt to auto-detect which is physically front/rear; the user
  identifies this visually on first run.
- If fewer than 2 capture-capable cameras are found at startup, the
  camera-switch control is disabled (not hidden) rather than erroring out.
- Each camera's live pipeline:
  `v4l2src device=<path> ! videoconvert ! gtk4paintablesink`, rendered
  directly into a `GtkPicture` widget via GStreamer's GTK4 paintable sink —
  no manual frame-to-image conversion.
- Switching cameras **tears down** the active pipeline and **builds a new
  one** on the other device, rather than hot-swapping the `device` property
  on a live pipeline. This is simpler and more reliable than in-place
  device swapping; the ~100–200ms rebuild latency is not perceptible for an
  infrequent, deliberate action.
- Bound to:
  - A visible flip-camera icon button, bottom corner of the preview
    (iPad-style placement).
  - A keyboard shortcut (`C`).

## Photo Capture

- Triggered by a shutter button (bottom-center, iPad-style) and/or
  `Space`/`Return`.
- Grabs a single full-resolution frame from the currently active pipeline,
  encodes it with GStreamer's `jpegenc`, and writes it to:
  `~/Pictures/IMG_YYYYMMDD_HHMMSS.jpg`
  (local timestamp of capture; matches common camera-app naming
  conventions).
- On capture, show a brief shutter flash/animation over the preview as
  feedback that a photo was taken.
- No user-facing settings for resolution/quality in v1 — uses the camera's
  default/negotiated capture format.

## UI Layout

- `AdwApplicationWindow` with a slim header bar (title: "Camera").
- Full-bleed `GtkPicture` live preview inside a `GtkOverlay`.
- Shutter button and camera-switch button float over the bottom edge of the
  preview, overlaid on the video rather than in a separate toolbar —
  minimal chrome, camera-first layout (not a general GNOME utility-style
  window).

## Error Handling

- No cameras found at startup: show an in-window empty state (not a crash
  or blank preview) explaining no capture device was detected.
- Camera open/pipeline failure (e.g. device busy, permissions): show an
  inline error state in place of the preview with the underlying GStreamer
  error message; app remains usable (can still try switching cameras).
- Photo write failure (e.g. `~/Pictures` missing or unwritable): surface a
  toast/notification with the error; do not silently drop the shot.

## Future Extensibility: QR/Barcode Detection

Not built in v1, but the pipeline design should not block adding it later:

- Add a `tee` after `videoconvert` with a second branch through
  GStreamer's `zbar` element for QR/barcode detection, running alongside
  the existing preview branch.
- Listen on the GStreamer bus for `zbar` detection messages; on a hit,
  surface a toast/overlay with the decoded content, clickable if it's a
  URL.
- This is a design constraint on how the pipeline is structured (must be
  easy to `tee` off of), not an implementation task for v1.

## Testing

- Manual verification on the target device (Getac V110 G3): launch via
  `cam` and via the app grid, confirm live preview appears, switch cameras
  with both the button and the `C` key, take a photo and confirm the file
  lands in `~/Pictures` with the expected name and viewable content.
- Manual verification of error states: temporarily deny access to
  `/dev/video0` (e.g. via permissions) or hold a camera open with another
  process to confirm the inline error state appears rather than a crash.
