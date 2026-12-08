# Clawd flashen

Diese Anleitung ist für dich als Hersteller: Firmware einmalig auf den ESP32-C3 SuperMini
(oder ESP32-S3 SuperMini) spielen,
bevor Clawd an den Endanwender geht. Danach braucht der Endanwender keine Arduino-Software.

Du hast zwei Wege. **Weg A** (VS Code + PlatformIO) ist der einfachste:
Alle Einstellungen stecken schon im Projekt. **Weg B** ist die Arduino IDE.

---

## Weg A: VS Code + PlatformIO (empfohlen)

### Einmalig einrichten

1. **Visual Studio Code** installieren: https://code.visualstudio.com
2. In VS Code links auf **Erweiterungen** klicken, **PlatformIO IDE** suchen und installieren.
   Danach VS Code neu starten. Beim ersten Start richtet PlatformIO sich ein paar Minuten lang ein.
3. Nur Linux: Deinen Benutzer in die Gruppe `dialout` aufnehmen, danach ab- und wieder anmelden.
   Ohne die udev-Regeln von PlatformIO findet Linux das Board eventuell nicht:
   ```sh
   sudo usermod -aG dialout $USER
   curl -fsSL https://raw.githubusercontent.com/platformio/platformio-core/develop/platformio/assets/system/99-platformio-udev.rules | sudo tee /etc/udev/rules.d/99-platformio-udev.rules
   sudo udevadm control --reload-rules && sudo udevadm trigger
   ```

### Flashen

1. In VS Code **Datei → Ordner öffnen** und den Ordner **clawd-buttons** wählen,
   also den Ordner, in dem `platformio.ini` liegt.
2. Board per USB-C anstecken.
3. Unten in der blauen Statusleiste auf den **Pfeil nach rechts (→, „Upload“)** klicken.
   - Beim ersten Mal lädt PlatformIO die ESP32-Werkzeuge herunter. Das dauert ein paar Minuten.
4. Warten, bis im Terminal **SUCCESS** steht. Danach einmal **RESET** drücken
   oder das Board ab- und wieder anstecken.

Für mehrere Geräte: Board anstecken, Upload klicken, nächstes Board. Oder im Terminal:
```sh
pio run -t upload
```

Board-Typ, USB-Modus, Flash-Größe (4 MB) und Upload-Methode stehen in `platformio.ini`.
Du musst nichts einstellen.

**Board-Variante:** Standard ist der **ESP32-C3** SuperMini. Für einen **ESP32-S3** SuperMini
unten in der Statusleiste auf `env:clawd-c3` klicken und `env:clawd-s3` wählen
(oder `pio run -e clawd-s3 -t upload`). Meldet der Upload „This chip is ESP32-C3, not ESP32-S3“
(oder umgekehrt), ist die falsche Variante gewählt.

---

## Weg B: Arduino IDE

### Einmalig einrichten

1. **Arduino IDE 2** installieren: https://www.arduino.cc/en/software
2. Links auf das **Boardverwalter-Symbol** klicken (zweites Symbol), nach **esp32** suchen
   und **„esp32 by Espressif Systems“** installieren.
   - Taucht es nicht auf: *Einstellungen → Zusätzliche Boardverwalter-URLs* →
     `https://espressif.github.io/arduino-esp32/package_esp32_index.json` eintragen.

### Flashen

1. `firmware/clawd_buttons/clawd_buttons.ino` öffnen.
2. Board per USB-C anstecken.
3. Im Menü **Werkzeuge** einstellen:

   | Einstellung | ESP32-C3 SuperMini | ESP32-S3 SuperMini |
   |---|---|---|
   | Board | **ESP32C3 Dev Module** | **ESP32S3 Dev Module** |
   | USB Mode | – | **USB-OTG (TinyUSB)** |
   | USB CDC On Boot | **Enabled** | **Disabled** |
   | Flash Size | **4MB** | **4MB** |
   | Port | macOS: `/dev/cu.usbmodem…`, Linux: `/dev/ttyACM0`, Windows: `COMx` | ebenso |

4. **Hochladen** klicken und danach einmal **RESET** drücken.

---

## Wenn das Hochladen nicht klappt

Ein fabrikneues Board oder eines mit abgestürzter Firmware muss man manchmal von Hand
in den Flash-Modus versetzen:

1. **BOOT**-Taste am Board gedrückt halten.
2. Kurz **RESET** drücken.
3. **BOOT** loslassen.
4. Noch einmal hochladen. In der Arduino IDE vorher den Port neu auswählen, er heißt jetzt evtl. anders.
5. Danach einmal **RESET** drücken.

---

## Prüfen, ob alles passt

Nach dem Flashen und einem Reset:

1. **Gerät wird erkannt:**
   - macOS: `ls /dev/cu.usbmodem*` zeigt einen Eintrag.
   - Linux: `ls /dev/serial/by-id/` zeigt beim C3 `usb-Espressif_USB_JTAG_serial_debug_unit_…`,
     beim S3 `usb-Clawd_Clawd_Buttons_CLAWD-if…`.
2. **Tasten funktionieren** (nur S3): In einem Texteditor tippt links `1`, rechts `2`.
   Der C3 kann keine Tastatur simulieren, seine Tasten testest du in Schritt 4.
3. **LED funktioniert** (nur wenn das Hook-Skript installiert ist):
   ```sh
   echo '{}' | perl ~/.claude/clawd.pl busy   # LED an
   echo '{}' | perl ~/.claude/clawd.pl idle   # LED aus
   ```
   Beim C3 leuchtet die blaue LED, beim S3 die RGB-LED orange. Leuchtet sie beim S3 grün statt orange,
   in der Firmware `LED_R` und `LED_G` tauschen und neu flashen.
4. **Tasten funktionieren** (beide Boards):
   ```sh
   echo '{"tool_name":"Bash","tool_input":{}}' | CLAWD_TIMEOUT=15 perl ~/.claude/clawd.pl permission
   ```
   Die LED blinkt. Eine Taste drücken: Im Terminal erscheint `"behavior":"allow"` (links und rechts)
   bzw. `"behavior":"deny"` (Mitte).

Danach kann Clawd an den Endanwender gehen. Was der tun muss, steht in `ANLEITUNG-MAC.md`.
