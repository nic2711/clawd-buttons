// Clawd Buttons – three buttons for Claude Code permission prompts
//
// Boards: ESP32-C3 SuperMini or ESP32-S3 SuperMini (detected automatically)
//
// PlatformIO / VS Code: open the project folder (with platformio.ini), click "Upload".
//
// Arduino IDE (esp32 core 2.x or 3.x):
//   ESP32-C3:  Board "ESP32C3 Dev Module", USB CDC On Boot: "Enabled"
//   ESP32-S3:  Board "ESP32S3 Dev Module", USB Mode: "USB-OTG (TinyUSB)",
//              USB CDC On Boot: "Disabled"
//
// Clawd shows up on the computer as a serial device and talks to the hook
// script (host/clawd.pl). The S3 additionally acts as a USB keyboard
// (fallback without the hook). The C3 cannot do that, it has no USB-OTG.
//
// Buttons (left to right), each wired between GPIO and GND:
//   GPIO 7  Allow
//   GPIO 6  Deny
//   GPIO 5  Always allow
//
// While the hook waits for an answer (LED blinks), a button press sends
// "allow" / "deny" / "always" to the hook, no matter which window is active.
// S3 only: without a waiting hook, Clawd types "1" / Esc / "2" into the active window.
//
// LED (built-in LED):
//   off      Claude is done / waiting for a new prompt
//   on       Claude is working
//   blinks   Claude is waiting for a permission -> press a button
//
// Serial protocol (lines ending in \n):
//   Host -> Clawd:   "wait <s> <id>"  request <id> pending, LED blinks, buttons answer the hook
//                    "release"   request ended without an answer
//                    "busy" / "idle"    LED on / off (ignored while a request is pending)
//                    "busy!" / "idle!"  LED on / off, ends a pending request
//                    "ping"      Clawd replies "clawd <uptime in ms>"
//   Clawd -> Host:   "allow <id>" / "deny <id>" / "always <id>"
//                    The id lets the hook ignore late answers meant for an older request.

#include <Arduino.h>

// A USB keyboard is only possible with USB-OTG (ESP32-S3) in TinyUSB mode
#if SOC_USB_OTG_SUPPORTED && !ARDUINO_USB_MODE
  #define HAS_KEYBOARD 1
  #include "USB.h"
  #include "USBHIDKeyboard.h"
  #include "USBCDC.h"
#else
  #define HAS_KEYBOARD 0
#endif

// ---------- Configuration ----------

const uint8_t PIN_ALLOW  = 7;
const uint8_t PIN_DENY   = 6;
const uint8_t PIN_ALWAYS = 5;

#if CONFIG_IDF_TARGET_ESP32C3
  // ESP32-C3 SuperMini: blue LED on GPIO 8, lit when LOW
  const uint8_t LED_PIN = 8;
  #define LED_IS_RGB 0
  #define LED_ACTIVE_LOW 1
#else
  // ESP32-S3 SuperMini: RGB LED (WS2812) on GPIO 48
  const uint8_t LED_PIN = 48;
  #define LED_IS_RGB 1
  #define LED_ACTIVE_LOW 0
#endif
// RGB LED color. If it looks green instead of orange, swap R and G.
const uint8_t LED_R = 60, LED_G = 20, LED_B = 0;

const uint32_t DEBOUNCE_MS = 25;
const uint32_t BLINK_MS    = 200;

// ---------- End of configuration ----------

#if HAS_KEYBOARD
  USBHIDKeyboard Keyboard;
  USBCDC ClawdSerial;
  #define LINK ClawdSerial
#else
  #define LINK Serial   // C3: USB-Serial/JTAG ("USB CDC On Boot" enabled)
#endif

enum State { ST_IDLE, ST_BUSY, ST_WAITING };
State state = ST_IDLE;
uint32_t waitUntil = 0;   // safety net in case the hook dies
String waitId;            // id of the pending request, echoed back with the answer
bool hostSeen = false;    // buttons only drive the LED once the host has sent something

struct Button {
  uint8_t pin;
  bool stable;       // debounced state (HIGH = released)
  bool lastRead;
  uint32_t changedAt;
};

Button buttons[3] = {
  {PIN_ALLOW,  HIGH, HIGH, 0},
  {PIN_DENY,   HIGH, HIGH, 0},
  {PIN_ALWAYS, HIGH, HIGH, 0},
};

const char *ANSWERS[3] = {"allow", "deny", "always"};

// rgbLedWrite exists since Arduino-ESP32 3.x, before that it was called neopixelWrite
#if ESP_ARDUINO_VERSION_MAJOR >= 3
  #define RGB_WRITE rgbLedWrite
#else
  #define RGB_WRITE neopixelWrite
#endif

void ledSet(bool on) {
#if LED_IS_RGB
  if (on) RGB_WRITE(LED_PIN, LED_R, LED_G, LED_B);
  else    RGB_WRITE(LED_PIN, 0, 0, 0);
#else
  digitalWrite(LED_PIN, (on != LED_ACTIVE_LOW) ? HIGH : LOW);
#endif
}

void updateLed() {
  static int last = -1;
  bool on;
  switch (state) {
    case ST_BUSY:    on = true; break;
    case ST_WAITING: on = (millis() / BLINK_MS) % 2 == 0; break;
    default:         on = false; break;
  }
  if (on != last) {
    ledSet(on);
    last = on;
  }
}

void onPress(uint8_t index) {
  if (state == ST_WAITING) {
    // Answer to the waiting hook
    // No flush() here: on the ESP32-C3 (HWCDC) flush() can discard data that
    // is still queued, and the interrupt sends the queue on its own anyway.
    LINK.print(String(ANSWERS[index]) + " " + waitId + "\n");
    state = (index == 1) ? ST_IDLE : ST_BUSY;
    return;
  }

#if HAS_KEYBOARD
  // Fallback without the hook: type into the active window
  switch (index) {
    case 0: Keyboard.write('1');     break;  // Yes
    case 1: Keyboard.write(KEY_ESC); break;  // No
    case 2: Keyboard.write('2');     break;  // Yes, don't ask again
  }
  if (hostSeen) state = (index == 1) ? ST_IDLE : ST_BUSY;
#endif
}

void readButtons() {
  uint32_t now = millis();
  for (uint8_t i = 0; i < 3; i++) {
    Button &b = buttons[i];
    bool r = digitalRead(b.pin);
    if (r != b.lastRead) {
      b.lastRead = r;
      b.changedAt = now;
    }
    if (r != b.stable && now - b.changedAt >= DEBOUNCE_MS) {
      b.stable = r;
      if (r == LOW) onPress(i);
    }
  }
}

void handleCommand(const String &cmd) {
  if (cmd.startsWith("wait")) {
    // "wait <seconds> <id>"
    int sp1 = cmd.indexOf(' ');
    int sp2 = sp1 < 0 ? -1 : cmd.indexOf(' ', sp1 + 1);
    long secs = sp1 < 0 ? 60 : cmd.substring(sp1 + 1, sp2 < 0 ? cmd.length() : sp2).toInt();
    waitId = sp2 < 0 ? "" : cmd.substring(sp2 + 1);
    if (secs <= 0) secs = 60;
    state = ST_WAITING;
    waitUntil = millis() + (uint32_t)secs * 1000 + 5000;
  } else if (cmd == "release") {
    if (state == ST_WAITING) state = ST_IDLE;
  } else if (cmd == "busy!") {
    state = ST_BUSY;
  } else if (cmd == "idle!") {
    state = ST_IDLE;
  } else if (cmd == "busy" || cmd == "idle") {
    if (state != ST_WAITING) state = (cmd == "busy") ? ST_BUSY : ST_IDLE;
  } else if (cmd == "ping") {
    LINK.print("clawd ");
    LINK.print(millis());
    LINK.print('\n');
    return;
  } else {
    return;  // ignore anything unknown (e.g. modem probes on Linux)
  }
  hostSeen = true;
}

void readSerial() {
  static String line;
  while (LINK.available()) {
    char c = LINK.read();
    if (c == '\n' || c == '\r') {
      line.trim();
      if (line.length()) handleCommand(line);
      line = "";
    } else if (line.length() < 48) {
      line += c;
    }
  }
}

void setup() {
  for (auto &b : buttons) pinMode(b.pin, INPUT_PULLUP);
#if !LED_IS_RGB
  pinMode(LED_PIN, OUTPUT);
#endif
  ledSet(false);

#if HAS_KEYBOARD
  USB.productName("Clawd Buttons");
  USB.manufacturerName("Clawd");
  USB.serialNumber("CLAWD");
  Keyboard.begin();
  ClawdSerial.begin();
  USB.begin();
#else
  Serial.begin(115200);
  // Keep the default TX timeout (100 ms). A timeout of 0 makes HWCDC::flush()
  // and write() treat the host as disconnected and drop queued data.
#endif
}

void loop() {
  readButtons();
  readSerial();
  if (state == ST_WAITING && (int32_t)(millis() - waitUntil) > 0) state = ST_IDLE;
  updateLed();
  delay(2);
}
