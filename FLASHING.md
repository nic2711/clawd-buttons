# Flashing Clawd

This guide is for you as the maker: flash the firmware onto the ESP32-C3 SuperMini
(or ESP32-S3 SuperMini) once, before Clawd goes to the end user.
After that, the end user doesn't need any Arduino software.

There are two ways. **Option A** (VS Code + PlatformIO) is the easiest:
all settings are already part of the project. **Option B** is the Arduino IDE.

---

## Option A: VS Code + PlatformIO (recommended)

### One-time setup

1. Install **Visual Studio Code**: https://code.visualstudio.com
2. In VS Code, click **Extensions** on the left, search for **PlatformIO IDE** and install it.
   Then restart VS Code. On first start, PlatformIO spends a few minutes setting itself up.
3. Linux only: add your user to the `dialout` group, then log out and back in.
   Without PlatformIO's udev rules, Linux may not find the board:
   ```sh
   sudo usermod -aG dialout $USER
   curl -fsSL https://raw.githubusercontent.com/platformio/platformio-core/develop/platformio/assets/system/99-platformio-udev.rules | sudo tee /etc/udev/rules.d/99-platformio-udev.rules
   sudo udevadm control --reload-rules && sudo udevadm trigger
   ```

### Flash

1. In VS Code, choose **File → Open Folder** and select the **clawd-buttons** folder,
   i.e. the folder that contains `platformio.ini`.
2. Connect the board via USB-C.
3. Click the **right arrow (→, "Upload")** in the blue status bar at the bottom.
   - The first time, PlatformIO downloads the ESP32 tools. This takes a few minutes.
4. Wait until the terminal shows **SUCCESS**. Then press **RESET** once,
   or unplug the board and plug it back in.

For several devices: connect a board, click Upload, next board. Or in a terminal:
```sh
pio run -t upload
```

Board type, USB mode, flash size (4 MB) and upload method are set in `platformio.ini`.
There is nothing to configure.

**Board variant:** the default is the **ESP32-C3** SuperMini. For an **ESP32-S3** SuperMini,
click `env:clawd-c3` in the status bar and select `env:clawd-s3`
(or run `pio run -e clawd-s3 -t upload`). If the upload reports "This chip is ESP32-C3, not ESP32-S3"
(or the other way round), the wrong variant is selected.

---

## Option B: Arduino IDE

### One-time setup

1. Install **Arduino IDE 2**: https://www.arduino.cc/en/software
2. Click the **Boards Manager icon** on the left (second icon), search for **esp32**
   and install **"esp32 by Espressif Systems"**.
   - If it doesn't show up: *Settings → Additional boards manager URLs* →
     add `https://espressif.github.io/arduino-esp32/package_esp32_index.json`.

### Flash

1. Open `firmware/clawd_buttons/clawd_buttons.ino`.
2. Connect the board via USB-C.
3. In the **Tools** menu, set:

   | Setting | ESP32-C3 SuperMini | ESP32-S3 SuperMini |
   |---|---|---|
   | Board | **ESP32C3 Dev Module** | **ESP32S3 Dev Module** |
   | USB Mode | – | **USB-OTG (TinyUSB)** |
   | USB CDC On Boot | **Enabled** | **Disabled** |
   | Flash Size | **4MB** | **4MB** |
   | Port | macOS: `/dev/cu.usbmodem…`, Linux: `/dev/ttyACM0`, Windows: `COMx` | same |

4. Click **Upload**, then press **RESET** once.

---

## If the upload fails

A brand-new board, or one with crashed firmware, sometimes has to be put into
flash mode by hand:

1. Hold the **BOOT** button on the board.
2. Briefly press **RESET**.
3. Release **BOOT**.
4. Upload again. In the Arduino IDE, select the port again first, its name may have changed.
5. Press **RESET** once afterwards.

---

## Check that everything works

After flashing and a reset:

1. **The device is detected:**
   - macOS: `ls /dev/cu.usbmodem*` shows an entry.
   - Linux: `ls /dev/serial/by-id/` shows `usb-Espressif_USB_JTAG_serial_debug_unit_…` for the C3,
     `usb-Clawd_Clawd_Buttons_CLAWD-if…` for the S3.
2. **Buttons type** (S3 only): in a text editor, the left button types `1`, the right one `2`.
   The C3 cannot act as a keyboard; you test its buttons in step 4.
3. **The LED works** (only with the hook script installed):
   ```sh
   echo '{}' | perl ~/.claude/clawd.pl busy   # LED on
   echo '{}' | perl ~/.claude/clawd.pl idle   # LED off
   ```
   The C3 lights its blue LED, the S3 its RGB LED in orange. If the S3 shows green instead of orange,
   swap `LED_R` and `LED_G` in the firmware and flash again.
4. **The buttons work** (both boards):
   ```sh
   echo '{"tool_name":"Bash","tool_input":{}}' | CLAWD_TIMEOUT=15 perl ~/.claude/clawd.pl permission
   ```
   The LED blinks. Press a button: the terminal shows `"behavior":"allow"` (left and right)
   or `"behavior":"deny"` (middle).

Now Clawd is ready for the end user. What they need to do is described in `MAC-SETUP.md`.
