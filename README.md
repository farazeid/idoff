# idoff

Turn off a MacBook's built-in display while an external monitor is connected — and turn it back on when you unplug. One ~100-line Swift file, no dependencies, free.

macOS has no setting for this (lowering brightness to zero still leaves the screen in the arrangement, so windows and the cursor can wander onto it). `idoff` removes the built-in display entirely, just like closing the lid, but you keep using the MacBook's keyboard and trackpad.

## Install

Needs the Xcode command-line tools (`xcode-select --install`).

```sh
git clone https://github.com/farazeid/idoff.git
cd idoff
make install   # builds, then runs `idoff watch` at every login
```

It appears in **System Settings → General → Login Items & Extensions → Allow in the Background**, where you can switch it off.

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
- When the last real monitor is unplugged, macOS creates a placeholder display with no vendor ID and no physical size. `watch` ignores it, so the built-in comes back.
- `watch` reacts to display-change events and also checks every 2 seconds as a fallback. It uses effectively 0% CPU and logs only when the display setup changes, to `/tmp/idoff.log`.

Tested on macOS 27 (Apple Silicon, M4 Pro).

## License

MIT
