# ZARIYA: Base App (Flutter, Android + iOS)

ZARIYA is a UPI payment app for blind and low-vision users. You use it by **voice, swipes and entering digits by touch** (braille, line crossing, or direction changes), not by reading or tapping small buttons.

This is the Flutter version of the Kotlin Base App in the parent folder. It has the same screens, wording, gestures, timings and payment flow, from one codebase for Android and iOS.

The scanner uses the phone's real camera and reads UPI QR codes. Digit recognition and real UPI payments are **not** here. They come from the ML and Payment teams through the interfaces in [`packages/zariya_contracts`](packages/zariya_contracts). Until then those two run on mocks, so **no money is ever sent**, even though the app says "Payment successful".

---

## Set up

1. Install Flutter 3.50 or newer. On Windows, add these two folders to your `Path`:
   - the `bin` folder of the Flutter SDK
   - `C:\Windows\System32\WindowsPowerShell\v1.0`, if it is missing (Flutter needs it and stops with "PowerShell executable not found" otherwise)
2. For Android: install Android Studio, then run `flutter doctor` and fix anything it reports under "Android toolchain".
3. For iOS: you need a Mac with Xcode, or a cloud build service that provides one. iOS apps can't be built on Windows.

```bash
flutter pub get
flutter run                # run on the connected phone or emulator
flutter test               # all tests
flutter analyze            # static checks
flutter build apk          # Android app
flutter build ipa          # iOS app (Mac only; set your Apple team in Xcode first)
```

In a debug build, everything the app says is also printed to the console, prefixed with `VoiceGuide:`.

---

## The user journey

```
Splash ─▶ Home (fingerprint) ─swipe right─▶ Scanner ─(QR found)─▶ Amount (enter digits)
             │                                                        │ swipe right
             └─swipe left─▶ Voice Payment (placeholder)               ▼ (fingerprint)
                                                                  PIN (enter 4 digits)
                                                                      │ swipe right
                                                                      ▼
   Home ◀── Receipt ◀── Success ◀─────────────────────────────── Processing
        (auto, 10 s)  (auto)                                          │
                                                                      ▼
                                                   Failed ── swipe right ─▶ PIN (retry)
                                                     └──── swipe left ──▶ Home
```

- **Double tap** repeats the instructions on any screen.
- **One short buzz:** the swipe was accepted. **Two buzzes:** it isn't available here.
- **While entering digits, swipes are off**, so a stroke is part of a digit, not a swipe. They come back when the app says "Swipe right to confirm or left to re-enter".
- After 4 s without a new digit, the amount moves on to the confirm step.

### Entering digits

Many blind users don't know how to draw digits, but many read braille, so there are three ways to enter digits. Choose one with `digitInput` in [`lib/core/di/app_container.dart`](lib/core/di/app_container.dart). The default is braille.

**Braille (`DigitInputMethod.braille`).** Braille digits only use the top four dots of the cell (they are the letters a to j), so the screen is split into a 2 × 2 grid:

```
┌─────────┬─────────┐
│  dot 1  │  dot 4  │
├─────────┼─────────┤
│  dot 2  │  dot 5  │
└─────────┴─────────┘
```

| Digit | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 0 |
|---|---|---|---|---|---|---|---|---|---|---|
| Dots | 1 | 1 2 | 1 4 | 1 4 5 | 1 5 | 1 2 4 | 1 2 4 5 | 1 2 5 | 2 4 | 2 4 5 |

- Press **all of a digit's dots at once**, then lift. Each finger buzzes as it lands. The digit is read when the last finger lifts.
- Fingers that clearly sit apart are read **relative to each other**: two fingers one above the other on the left are dots 1 and 2 even if both land in the top half. Only when all fingers are in one column (or row) does the screen half decide which. A single finger uses its quarter.
- A pattern that isn't a digit is spoken as "That is not a braille number". A press in which a finger slides is ignored.
- A quick one-finger tap is held back for 0.4 s, in case it is the first half of a double tap (which repeats the instructions). To enter the same one-finger digit twice (1 and 1), leave a short pause.
- The Amount screen marks where fingers are; the PIN screen never does.

**Direction changes (`DigitInputMethod.directionChanges`).** Run `flutter run --dart-define=ZARIYA_DIRECTION_INPUT=true` to use it for both amount and PIN. Tap for zero. For 1–9, keep one finger down and draw that many straight segments, turning between them. An L is 2 and a Z is 3. Each accepted segment buzzes. Use distinct turns (about 60 degrees or more). Lift to finish. More than nine segments prompts a retry. To enter two zeros in a row, pause half a second between taps. A quick double tap repeats the instructions. PIN strokes stay hidden.

**Line crossing (`DigitInputMethod.lineCrossing`).** One touch is one digit: each crossing of an invisible horizontal line adds one and buzzes. A touch with no crossings is 0. The number of lines is `DrawingScreenState.crossingLineCount`.

Neither method has been tried by blind users on a real phone yet. Things to check: whether TalkBack or VoiceOver, if switched on, take the multi-finger presses before the app sees them; and whether users prefer the phone flat on a table or held in both hands.

### Differences between Android and iPhone

| | Android | iPhone |
|---|---|---|
| Going back | System back button or gesture | Swipe left. On Amount and PIN while drawing: swipe right from the left edge |
| Unlock prompt | "Fingerprint required" | "Face ID or Touch ID required" |
| Finger or face not recognised | Spoken each time | iOS shows its own retry message and doesn't tell the app |

---

## Code structure

```
packages/zariya_contracts/   interfaces + data models for the ML and Payment teams
lib/
  main.dart, app.dart        start-up, splash, theme
  shell/main_shell.dart      shows the current screen; gestures, back button, background/foreground
  feature/                   one folder per screen (home, scan, entry, processing, result, voicepay)
  core/
    di/app_container.dart    the ONLY place where mocks are swapped for real services
    flow/payment_flow.dart   state machine: which screen, payee, amount, result
    voice/                   speech queue (voice_guide), sentences (prompts), engine (speech_engine)
    gesture/                 swipe/double-tap recognition, vibrations
    security/                fingerprint / Face ID
    ui/                      digit pads (braille, line crossing, direction changes), scanner frame, shared layouts and shapes
  l10n/app_en.arb            every spoken and displayed text
  scanner/                   the camera, and reading UPI QR codes
  mock/                      stand-ins for digit recognition and payment (and, in tests, the scanner)
android/…/MainActivity.kt    Android fingerprint prompt, keeps the screen on
test/
  core/                      state machine, gestures, voice
  scanner/                   camera and UPI QR codes
  journey_test.dart          the real UI driven by touches, from splash to receipt
```

---

## Plugging in a real service

1. Implement the interface from `zariya_contracts` in your own package.
2. Add that package to `pubspec.yaml`.
3. Change the matching line in [`app_container.dart`](lib/core/di/app_container.dart). No screen code changes.

| Interface | You must |
|---|---|
| `QrScanner` | Return the camera preview from `buildPreview`. Report hints, errors and the payee to the listener. Ask for the camera in `requestPermissions`. `stop()` must release the camera and be safe to call twice |
| `DigitRecognizer` | Return 0–9, or `null` if unsure (the app then asks for a clearer digit). You get black ink on white, cropped, at screen resolution |
| `PaymentGateway` | Return `PaymentSuccess` or `PaymentFailure(code)`. Don't keep the PIN: it is wiped when your future completes |

**The scanner** ([`camera_qr_scanner.dart`](lib/scanner/camera_qr_scanner.dart)) uses the `mobile_scanner` package. The phone asks for the camera the first time the scanner opens. It accepts `upi://pay` codes only:

- The payee name is read from the QR code itself and is **not verified** with the bank.
- An amount inside the code is ignored; the user always enters it.
- Bharat QR codes, which don't start with `upi://`, are reported as "not a payment QR code".
- It gives no "move left / closer" guidance yet.

**What the mocks do:** the recogniser **does not read your drawing**: amounts read as 1, 0, 0 and PINs as 1, 2, 3, 4. The payment always succeeds after 2.5 s.

---

## Security

- Fingerprint or Face ID is required when the app opens and again before the PIN.
- **If the phone has none set up, the app says so and continues without it**, as the Kotlin app does. Decide whether that is acceptable before handling real money.
- The PIN is entered without showing ink or finger positions, shown only as ● ○, never spoken, kept in a byte buffer (never a String) and wiped after every attempt.
- A payment can't be left while it is processing. Payment data is cleared on returning Home.
- Android backups are off.

## Adding a language

Copy `lib/l10n/app_en.arb` to, for example, `app_mr.arb`, change `"@@locale"` to `"mr"` and translate the values. The app then follows the phone's language. For iOS, also add the language to `CFBundleLocalizations` in `Info.plist`.

## Not done yet

- Real digit recognition and UPI payments.
- Spoken guidance for aiming the camera, Bharat QR codes, and amounts inside QR codes.
- Voice Payment is a placeholder.
- The account card and recent activity on Home are sample data.
- Release signing: Android release builds currently use the debug key, and iOS needs your Apple team.
- The iOS icon is enlarged from the 432 px Android logo. Replace it with a 1024 px original before the App Store.
