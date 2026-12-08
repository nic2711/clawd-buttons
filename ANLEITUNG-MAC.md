# Clawd mit Claude Code benutzen (macOS)

Clawd hat drei Tasten, mit denen du Berechtigungsanfragen von Claude Code beantwortest,
auch wenn das Terminal gerade nicht im Vordergrund ist.

| Taste | Funktion |
|---|---|
| **links** | **Allow**: einmal erlauben |
| **Mitte** | **Deny**: ablehnen und Claude anhalten |
| **rechts** | **Always allow**: erlauben und nicht mehr fragen (wie Option 2 im Dialog) |

Der normale Dialog im Terminal funktioniert weiterhin wie gewohnt.
Clawd ist nur eine zweite Möglichkeit, ihn zu beantworten.

## Was du brauchst

- einen Mac mit installiertem **Claude Code**
- Clawd und ein USB-C-Kabel
- den Ordner **clawd-buttons**, den du mit Clawd bekommen hast

Weitere Software musst du nicht installieren.

## Einrichtung (einmalig, ca. 2 Minuten)

### 1. Clawd anstecken

Clawd per USB-C mit dem Mac verbinden.

- Fragt macOS, ob das **Zubehör verbunden werden darf**: **Erlauben**.
- Öffnet sich der **Tastatur-Assistent** („Tastatur kann nicht erkannt werden“):
  einfach das Fenster schließen.

### 2. Einrichtungsskript ausführen

1. Das Programm **Terminal** öffnen (Spotlight: `Cmd + Leertaste`, „Terminal“ eingeben).
2. `cd ` eintippen (mit Leerzeichen danach), dann den Ordner **clawd-buttons**
   aus dem Finder ins Terminal-Fenster ziehen und **Enter** drücken.
3. Diesen Befehl eingeben und **Enter** drücken:
   ```sh
   sh install.sh
   ```
4. Es erscheinen Zeilen mit ✓. Fertig.

Das Skript ändert nur die Datei `~/.claude/settings.json` und legt vorher ein Backup an.

### 3. Claude Code neu starten

Alle offenen Claude-Code-Fenster schließen und Claude Code neu starten.
Erst dann ist Clawd aktiv.

## Benutzung

1. Arbeite ganz normal mit Claude Code.
2. Will Claude etwas tun, das deine Erlaubnis braucht, erscheint wie immer der Dialog im Terminal
   und **die LED an Clawd blinkt**.
3. Drück eine Taste an Clawd, egal welches Fenster gerade vorne ist.
   Du kannst auch wie gewohnt im Terminal antworten.

| LED | Bedeutung |
|---|---|
| aus | Claude ist fertig und wartet auf dich |
| leuchtet | Claude arbeitet |
| **blinkt** | Claude braucht eine Erlaubnis, jetzt drücken |

## Schnelltest

Zum Ausprobieren in Claude Code eingeben:
*„Leg eine Datei test.txt mit dem Inhalt hallo an.“*

Die LED blinkt. Wechsle in ein anderes Fenster und drück die **linke** Taste.
Claude legt die Datei an.

## Wenn etwas nicht klappt

**Die LED blinkt nicht, und die Tasten tun nichts** (oder tippen nur `1` / `2` ins aktive Fenster).
Die Einrichtung ist nicht aktiv. Prüfe, ob du Claude Code nach Schritt 2 neu gestartet hast.
Sonst Schritt 2 wiederholen.

**Die LED reagiert gar nicht.**
Clawd ab- und wieder anstecken. Dann im Terminal prüfen, ob Clawd erkannt wird:
```sh
ls /dev/cu.usbmodem*
```
Erscheint keine Zeile, ein anderes Kabel probieren. Manche USB-C-Kabel laden nur und übertragen keine Daten.

**Ich habe mehrere Claude-Code-Fenster offen.**
Clawd beantwortet immer die erste offene Anfrage. Weitere Anfragen beantwortest du im Terminal.

## Entfernen

Im Ordner **clawd-buttons** im Terminal:
```sh
sh install.sh --uninstall
```
Danach Claude Code neu starten. Clawd ist dann ohne Funktion.
