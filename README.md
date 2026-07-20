# Cam

A simple, native camera app for the GNOME desktop. Built with GTK4 and
libadwaita, Cam gives you a live camera preview and one-click photo capture
with the look and feel of a modern GNOME app.

## Features

- Live camera preview via GStreamer
- One-click photo capture, with a shutter flash and save-confirmation toast
- Switch between multiple connected cameras (button or `C` key)
- Photos saved as timestamped JPEGs (`IMG_YYYYMMDD_HHMMSS.jpg`) to your
  Pictures folder
- Friendly empty/error states when no camera is found or the pipeline fails

## Keyboard shortcuts

| Key                | Action          |
| ------------------ | --------------- |
| `Space` or `Enter`  | Take a photo    |
| `C`                 | Switch camera   |

## Installation

### Dependencies

- Meson and Ninja
- Vala compiler (`valac`)
- GTK4 (`gtk4`)
- libadwaita (`libadwaita-1`)
- GStreamer, including `gstreamer-video-1.0`
- GLib / GObject

On Debian/Ubuntu-based systems:

```sh
sudo apt install meson valac libgtk-4-dev libadwaita-1-dev \
    libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev
```

### Build and install

```sh
meson setup build
meson compile -C build
sudo meson install -C build
```

This installs the `cam` executable, along with its desktop entry and
supporting data files, relative to the configured prefix (default
`/usr/local`).

### Run without installing

```sh
meson setup build
meson compile -C build
./build/src/cam
```

## Running tests

```sh
meson test -C build
```

## Project layout

```
src/    Application source (Vala)
data/   Desktop entry and stylesheet
tests/  Unit tests
docs/   Design notes and implementation plans
```

## Knowledge graph

This repo includes a generated knowledge graph
(`.understand-anything/knowledge-graph.json`) describing Cam's architecture:
components, call relationships, layers, and a guided tour of the codebase.
It was produced with the [Understand-Anything](https://github.com/Lum1104/Understand-Anything)
Claude Code plugin, which is enabled automatically for this project via
`.claude/settings.json`.

To explore it interactively, open this repo in Claude Code and run:

```
/understand-anything:understand-dashboard
```

This starts a local dashboard for browsing the graph and tour. To
regenerate the graph after making changes, run `/understand-anything:understand`.

## License

Cam is licensed under the [MIT License](LICENSE).
