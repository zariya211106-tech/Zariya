# ZARIYA: Base App (Flutter, Android + iOS)

ZARIYA is a UPI payment app for blind and low-vision users. You use it by **voice, swipes and drawing digits on the screen**, not by reading or tapping small buttons.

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
Splash ─▶ Home (fingerprint) ─swipe right─▶ Scanner ─(QR found)─▶ Amount (draw digits)
             │                                                        │ swipe right
             └─swipe left─▶ Voice Payment (placeholder)               ▼ (fingerprint)
                                                                  PIN (draw 4 digits)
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
- **While drawing, swipes are off**, so the top bar of a "7" is ink, not a swipe. They come back when the app says "Swipe right to confirm or left to re-enter".
- A digit is finished when you lift your finger for 0.7 s. After 4 s without drawing, the amount moves on to the confirm step.

- **QR codes with an amount** (`am=` in the UPI code) skip the Amount screen: the PIN screen says "You are paying 10000 rupees to DMart" first. Swiping back from that PIN goes back to scanning, as the amount can't be changed.
- On Android the camera screen speaks for itself, including "This is not a payment QR code" (and keeps scanning).

### Hidden SOS (Android)

For when someone is forcing the user to pay. Nothing is said or shown, so whoever is watching can't tell.

- **Set up once:** on Home (after the fingerprint), hold one finger still for 2 s. The phone's contact picker opens; the chosen contact is saved and SMS and location permission are asked for. Until a contact is set, Home says how to do this.
- **Use, on any screen (including the camera):** tap 3 times quickly, then keep the 4th touch down for 1.5 s. One short buzz means a text message with a Google Maps link to the phone's location is on its way. No buzz: no contact is set, or SMS isn't allowed.
- The taps and the hold are never taken as input (no digit, no button press). Repeats within 30 s send nothing more.
- Code: `core/gesture/sos_gesture_detector.dart` (Flutter screens), `android/…/sos/` (sending, and the same gesture on the camera screen).
- The message is sent silently with Android's SMS service; it still shows in the Messages app's sent list. Google Play only allows apps that send SMS themselves after a review.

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
    ui/                      drawing pad, scanner frame, shared layouts and shapes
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
- An amount inside the code is ignored; the user always draws it.
- Bharat QR codes, which don't start with `upi://`, are reported as "not a payment QR code".
- It gives no "move left / closer" guidance yet.

**What the mocks do:** the recogniser **does not read your drawing**: amounts read as 1, 0, 0 and PINs as 1, 2, 3, 4. The payment always succeeds after 2.5 s.

---

## Security

- Fingerprint or Face ID is required when the app opens and again before the PIN.
- **If the phone has none set up, the app says so and continues without it**, as the Kotlin app does. Decide whether that is acceptable before handling real money.
- The PIN is drawn without visible ink, shown only as ● ○, never spoken, kept in a byte buffer (never a String) and wiped after every attempt.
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
