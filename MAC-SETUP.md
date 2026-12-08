# Using Clawd with Claude Code (macOS)

Clawd has three buttons that answer Claude Code's permission prompts,
even when the terminal is not in the foreground.

| Button | Function |
|---|---|
| **left** | **Allow**: allow once |
| **middle** | **Deny**: deny and stop Claude |
| **right** | **Always allow**: allow and don't ask again (like option 2 in the dialog) |

The normal dialog in the terminal keeps working as usual.
Clawd is just a second way to answer it.

## What you need

- a Mac with **Claude Code** installed
- Clawd and a USB-C cable
- the **clawd-buttons** folder that came with Clawd

You don't need to install any other software.

## Setup (one time, about 2 minutes)

### 1. Connect Clawd

Connect Clawd to the Mac via USB-C.

- If macOS asks whether to **allow the accessory to connect**: click **Allow**.

### 2. Run the setup script

1. Open the **Terminal** app (Spotlight: `Cmd + Space`, type "Terminal").
2. Type `cd ` (with a space after it), drag the **clawd-buttons** folder
   from Finder into the Terminal window and press **Enter**.
3. Type this command and press **Enter**:
   ```sh
   sh install.sh
   ```
4. Lines with ✓ appear. Done.

The script only changes the file `~/.claude/settings.json` and makes a backup first.

### 3. Restart Claude Code

Close all open Claude Code windows and start Claude Code again.
Clawd is only active after that.

## Usage

1. Work with Claude Code as usual.
2. When Claude wants to do something that needs your permission, the dialog appears in the
   terminal as always, and **the LED on Clawd blinks**.
3. Press a button on Clawd, no matter which window is in front.
   You can also answer in the terminal as usual.

| LED | Meaning |
|---|---|
| off | Claude is done and waiting for you |
| on | Claude is working |
| **blinking** | Claude needs a permission, press a button now |

## Quick test

To try it, type in Claude Code:
*"Create a file test.txt containing hello."*

The LED blinks. Switch to another window and press the **left** button.
Claude creates the file.

## Troubleshooting

**The LED doesn't blink and the buttons do nothing.**
The setup is not active. Check that you restarted Claude Code after step 2.
Otherwise repeat step 2.

**The LED doesn't react at all.**
Unplug Clawd and plug it back in. Then check in the terminal whether Clawd is detected:
```sh
ls /dev/cu.usbmodem*
```
If no line appears, try a different cable. Some USB-C cables only charge and don't transfer data.

**Something else is wrong.**
The log shows what happened. Send its last lines to whoever gave you Clawd:
```sh
tail -20 ~/.claude/clawd.log
```

**I have several Claude Code windows open.**
Clawd always answers the most recent open request. Answer any other requests in the terminal.

## Uninstall

In the **clawd-buttons** folder, in the terminal:
```sh
sh install.sh --uninstall
```
Then restart Claude Code. Clawd no longer does anything after that.
