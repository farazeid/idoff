# idoff (Internal Display Off)

## Brief

Turn off MacBook's built-in display while connected to an external monitor, then turn on built-in display when not connected to an external monitor.

One self-contained Swift file. Set to run on start.

## Why

macOS 27 has no setting for this. Lowering brightness to zero still leaves the screen in the arrangement, so windows and the cursor can wander onto it.

`idoff` removes the built-in display entirely, just like closing the lid, but you keep using the MacBook's keyboard and trackpad.

## Install

Needs the Xcode command-line tools:

```bash
xcode-select --install
```

```bash
git clone https://github.com/farazeid/idoff.git
cd idoff
make install   # builds, then runs `idoff watch` at every login
```

`idoff` appears in **System Settings → General → Login Items & Extensions → Allow in the Background**, where you can switch it off.

## Uninstall

Uninstall with `make uninstall`.

## Manual use

```sh
./idoff status   # list displays
./idoff off      # built-in off (refuses if no external monitor is connected)
./idoff on       # built-in back on
./idoff toggle
./idoff watch    # automatic mode (what the login item runs)
```

## How it works

- Uses the private CoreGraphics call `CGSConfigureDisplayEnabled`, the same mechanism behind DisableMonitor and BetterDisplay. Because it's private, a future macOS update could break it.
- Changes are session-scoped: logging out or rebooting always brings the built-in display back.
- macOS can provide a virtual display when the last physical monitor disconnects. `watch` checks macOS’s virtual-display flag as well as the vendor ID and screen size. If it cannot confirm a physical external monitor is present, it enables the built-in display.
- `watch` reacts to display-change events and also checks every 2 seconds as a fallback. It uses effectively 0% CPU and logs only when the display setup changes, to `/tmp/idoff.log`.

Tested on macOS 27 (Apple Silicon, M4 Pro).
