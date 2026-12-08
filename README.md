# Clawd Buttons

Three buttons on the 3D-printed Clawd answer Claude Code's permission prompts,
no matter which window is currently active. It works like the Stream Deck plugins:
through the Claude Code `PermissionRequest` hook.

**Clawd is an additional option.** The normal dialog in the terminal always appears immediately
and can be answered as usual. Whichever answers first, terminal or Clawd, wins.

| Button (from left) | GPIO | Function |
|---|---|---|
| 1 | 7 | Allow |
| 2 | 6 | Deny (denies and stops Claude, like Esc) |
| 3 | 5 | Always allow (like option 2 in the dialog, e.g. "allow all edits during this session") |

| LED | Meaning |
|---|---|
| off | Claude is done or waiting for a new prompt |
| on | Claude is working |
| blinking | Claude needs a permission, press a button now |

## How it works

```
Claude Code ──PermissionRequest──▶ clawd.pl ──"wait"───▶ Clawd (LED blinks)
Claude Code ◀──── allow/deny ───── clawd.pl ◀─"allow"── Clawd (button pressed)
```

- If you answer in the terminal, the hook notices it via the transcript, or because Claude Code
  kills it (on Esc). The LED turns off right away.
- If Clawd is not connected, the hook exits immediately and you get the normal dialog.
- Without the hook installed, the buttons do nothing on the **ESP32-C3**, because the C3 cannot
  act as a USB keyboard. The **ESP32-S3** then types `1` / `Esc` / `2` into the **active** window.

## 1. Flash the firmware

See [FLASHING.md](FLASHING.md). In short: open this folder in VS Code with PlatformIO
and click "Upload". The default is the ESP32-C3 SuperMini; for the S3 select the `clawd-s3` environment.

## 2. Set up the hook

Step-by-step guide for end users on macOS: [MAC-SETUP.md](MAC-SETUP.md).

macOS and Linux in a terminal, Windows in **Git Bash**:

```sh
./install.sh
```

Then restart Claude Code. Nothing else gets installed.
The script uses Perl, which comes preinstalled on macOS and Linux and is included
in Git for Windows.

`install.sh` copies `host/clawd.pl` to `~/.claude/` and registers the hooks in
`~/.claude/settings.json`, after making a backup. Running it again is safe and
updates the installation.

Remove: `./install.sh --uninstall`

## Settings

Optional, in the `"env"` block of `~/.claude/settings.json`:

| Variable | Meaning |
|---|---|
| `CLAWD_TIMEOUT` | Seconds Clawd listens for a button press (default 590). The terminal dialog is not affected. |
| `CLAWD_PORT` | Serial port, if it is not found automatically (macOS: `ls /dev/cu.usbmodem*`) |

Linux: your user must be in the `dialout` (or `uucp`) group.

## Limitations

- With several Claude sessions running at the same time, Clawd answers one request at a time.
  Answer any other requests in the terminal.
- Questions from Claude (`AskUserQuestion`) don't go through Clawd.
- Tested on Linux with Claude Code 2.1.339 and a simulated Clawd. On a real ESP32-C3, flashing
  and the serial connection were tested; the physical buttons and LED have not been verified yet.
  macOS and the ESP32-S3 are untested.
- Windows is untested. There the port is found via the Espressif USB vendor ID.
  If that fails, set `CLAWD_PORT` (COM5 corresponds to `/dev/ttyS4`).
