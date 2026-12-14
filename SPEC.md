# Hanukkah Scavenger Hunt App — Technical Specification (Flutter / Android)

## 1. Overview
A Hebrew (RTL) Android mobile application built in Flutter that guides teams through a 7-station Hanukkah scavenger hunt. The app minimizes manual supervision by using **Gemini 2.5 Flash** for image verification, deterministic logic for puzzles, and a **Guide QR Pass** fallback for any station.

## 2. Core Architecture & Navigation Flow
- **Language & Direction:** Hebrew (`he`), strictly RTL (`Directionality(textDirection: TextDirection.rtl)`).
- **Player-facing station names:** Teams visit stations in a circular, non-sequential order, so players never see "תחנה X". Every player-facing screen (AppBar titles, Ready, Transition, station cards) shows only the station's catchy name: 1 `צייד האותיות`, 2 `אתגר הסביבונים`, 3 `מגדל הכוסות`, 4 `אתגר מקלות הסושי`, 5 `המילה הסודית`, 6 `נר בבקבוק`, 7 `באנו חושך לגרש`. Progress is shown as "שלב X מתוך 7". Numeric IDs `1`–`7` stay internal (routing, `shared_preferences`, `START|...` QR codes) and are visible only in Admin Mode, e.g. `אתגר מקלות הסושי (4)`.
- **Fixed Circular Order (First 6 Stations):** `[4, 1, 2, 7, 3, 6]`
- **Final Station (7th step for all teams):** Station `5` (always unlocked only after completing all 6 circular stations).
- **Progression Logic:**
    1. App starts on the **Start Scan Screen** (unless saved state exists in `shared_preferences`).
    2. Team scans a `START` QR code containing their starting station ID (one of `4, 1, 2, 7, 3, 6`), their secret `groupWord` (for Station 5), and their Gemini `apiKey`.
    3. The app shows the **Ready Screen** (see §7); "התחל מרוץ!" starts the race timer and opens the first station.
    4. `stepIndex` runs from `0` to `5` along the circular array starting from the index of `startStation`. Completing a station (AI, puzzle or Guide Pass) shows the **Station Transition Screen**; "המשך לתחנה הבאה" advances `stepIndex`.
    5. At `stepIndex == 6`, the app opens **Station 5 (Final)**.
    6. Completing Station 5 opens the **Run to Guide Screen** (timer still running); the guide's `GUIDE|PASS` stops the timer and opens the **Victory Screen**.
- **State Persistence (`shared_preferences`):** Persist `startStation`, `groupWord`, `apiKey`, `currentStepIndex` (0..6), `stationCompleted` (on the Transition / Run-to-guide screen), `isFinished`, `raceStartTimeMs`, `raceEndTimeMs`, `raceElapsedMs`, `fontScale` (default `1.0`), and in-progress Station 1 photos/status so accidental app closure never loses progress or the current screen.

## 3. QR Code Protocol (`|` delimited)
All QR scanning uses `mobile_scanner`.
1. **Start QR:** `START|<startStationId>|<groupWord>|<apiKey>`
    - Example: `START|4|חנוכה|AIzaSy...`
    - Valid `startStationId`: `4`, `1`, `2`, `7`, `3`, `6`.
2. **Guide Override QR:** `GUIDE|PASS`
    - On a station: immediately completes it (→ Transition Screen). Optional on regular stations, which also complete on their own.
    - On the Run to Guide Screen: stops the race timer (→ Victory Screen).
    - Elsewhere (Ready / Transition / Victory): no effect.
3. **Station 5 Letter QR:** `LETTER|<singleHebrewChar>`
    - Example: `LETTER|ו`

## 4. AI Verification Service (Gemini 2.5 Flash)
- **Endpoint:** `POST https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent` (via `http` package).
- **Authentication:** Send the API key in the `x-goog-api-key: $apiKey` HTTP header — never as a URL query parameter, so it cannot leak through URL logging.
- **Image Preprocessing:** Before sending, resize/compress captured images to max width `1024px` and JPEG quality `75` (using `image_picker` maxWidth/imageQuality).
- **Response Contract:** Prompt Gemini to return **strict JSON only**:
  ```json
  {"confidence": 85, "passed": true, "reason": "הסבר קצר בעברית"}
  ```
- **Pass Threshold:** `confidence >= 60`.
- **Fallback UX:** On every AI station, if verification fails (or network fails), display the Hebrew `reason` and two clear buttons: "נסה שוב" (Retry) and "אישור מדריך (סריקת QR)" (Guide Override).

## 5. Settings & Admin Mode
Accessible from an AppBar gear icon on every screen:

- **Font Size Control:** Increase / decrease global text scale (`0.85` to `1.5`), persisted via `shared_preferences`.
- **Admin Mode Unlock:** Button "מצב מנהל" opens a PIN dialog. Correct PIN: `643216`.
- **Admin Controls (visible only when unlocked):**
    - **Jump to Station:** Direct buttons for Stations `1`–`7`, Start Screen, Ready Screen, Run to Guide Screen, and Victory Screen.
    - **Manual Start Config:** Dropdown to pick `startStation` (`4, 1, 2, 7, 3, 6`), `groupWord` (`חנוכה`, `מכבים`, `מלחמה`, `חשמונאי`, `שלהבת`), and text field for `apiKey` (allows full testing without printing QR codes).
    - **Simulate Guide Pass:** Button to pass the current station immediately without scanning.
    - **Reset Progress:** Clears saved game state (including `raceStartTimeMs`, `raceEndTimeMs`, `raceElapsedMs`) and returns to Start Screen.

## 6. The 7 Stations

- **Autonomous regular stations:** Stations 1, 2, 3, 4, 6 and 7 complete on their own — on AI approval (1, 2, 3, 4, 6) or on passing the quiz (7) — and go straight to the Transition Screen (or to Station 5 after the 6th station). No guide scan is required. Every one of them keeps the optional "אישור מדריך (סריקת QR)" button (`GUIDE|PASS`) as a fallback when the AI or the team gets stuck.
- **Guide required only in the finale:** Station 5 (the team collects the 15 letter cards from the central guide) and the Run to Guide Screen (only the guide's `GUIDE|PASS` stops the race timer → Victory).
- **Physical photo stations (2, 3, 6)** show numbered steps:
    1. גשו לתחנה הפיזית ובצעו את המשימה.
    2. לאחר שסיימתם, צלמו את התוצאה באפליקציה לאישור ה-AI.
    3. אם ה-AI לא זיהה או אישר — גשו למדריך שיאשר לכם מעבר לשלב הבא.

- **Station 1 — צייד האותיות (`חנוכה`):**
    - 5 slots corresponding to the letters `ח`, `נ`, `ו`, `כ`, `ה`.
    - For each slot: user captures a photo via camera and enters a Hebrew word describing what they photographed.
    - AI verifies: (a) the described object is clearly visible in the photo, and (b) the Hebrew word starts with the target letter.
    - Station completes when all 5 letters pass (or via Guide QR).
- **Station 2 — אתגר הסביבונים:**
    - Instructions: Spin 5 dreidels simultaneously and photograph them standing/spinning.
    - AI verifies 5 upright/spinning dreidels (`>= 60%`). Prominent Guide QR button.
- **Station 3 — מגדל הכוסות:**
    - Instructions: Build a cup tower of 44 cups representing the candles lit each night of Hanukkah.
    - AI verifies a tall cup tower (`>= 60%`). Prominent Guide QR button.
- **Station 4 — אתגר מקלות הסושי:**
    - Instructions: Place 8 candles + Shamash into a Hanukkiah using chopsticks only.
    - Numbered steps: (1) גשו פיזית לתחנת החנוכייה ומקלות הסושי. (2) הכניסו 8 נרות ושמש לחנוכייה באמצעות מקלות סושי בלבד. (3) צלמו את החנוכייה המוכנה לאישור ה-AI – ברגע שהיא מאושרת עוברים לשלב הבא. אם ה-AI לא אישר, מדריך יכול לאשר לכם מעבר.
    - Photo capture + AI verifies a Hanukkiah with 8 candles and a Shamash (`>= 60%`). AI approval completes the station immediately (no guide scan); the optional Guide QR override remains available.
- **Station 5 (FINAL) — המילה הסודית (Deterministic, No AI):**
    - Prominent top callout: "עוד לא קיבלתם קלפים? גשו למדריך המרכזי כדי לקבל את חבילת 15 קלפי האותיות של הקבוצה שלכם".
    - Displays a Hanukkah riddle story containing the 5 possible group words (`חנוכה`, `מכבים`, `מלחמה`, `חשמונאי`, `שלהבת`), ending with the hint: "תזכרו שמותר להשתמש רק בשמש".
    - Below the story, the instruction paragraph: "ועכשיו תורכם! קיבלתם מהמדריך חבילה של 15 קלפים עם אותיות. בעזרת האותיות שבקלפים תוכלו להרכיב מילה סודית אחת מתוך הסיפור שלמעלה. הרכיבו את המילה, הקלידו אותה למטה, ולאחר מכן סרקו את הברקוד של הקלף הנכון." followed by the hint.
    - Team receives 15 letter QR cards from the guide, finds their `groupWord`, types it into a text field, and clicks "סרוק את הברקוד".
    - Validation: typed word (trimmed) == `groupWord` AND scanned QR == `LETTER|<middleCharOfGroupWord>`.
    - Middle letters: `חנוכה`->`ו`, `מכבים`->`ב`, `מלחמה`->`ח`, `חשמונאי`->`ו`, `שלהבת`->`ה`.
    - Guide QR fallback also supported.
- **Station 6 — נר בבקבוק:**
    - Instructions: Tie a candle to a team member and lower it into a bottle; photograph the candle suspended inside the bottle.
    - AI verifies a candle inside a bottle (do not require the thin string to be visible) (`>= 60%`). Guide QR fallback.
- **Station 7 — באנו חושך לגרש (Quiz, No AI):**
    - Data stored in a dedicated, easy-to-edit file `lib/data/station7_questions.dart` with 10 Hebrew visual-memory questions about the image (4 multiple-choice options each) and the image asset (`assets/images/hanukkah_quiz.jpg`).
    - Phase A: Display the image full-width with a button "התחל שאלות".
    - Phase B: Hide the image. Present 3 random non-repeating questions in a row, each with a 10-second countdown timer.
    - If all 3 are answered correctly -> station complete.
    - Streak indicator "שאלה X מתוך 3" with one dot per question.
    - Correct answer: tapped button turns green with a check icon; taps are locked for ~700ms, then the next question (or the Transition Screen after 3/3).
    - Wrong answer: tapped button turns red; timer reaching 0: red timeout banner. Either way show "אופס! טעיתם — הסתכלו שוב על התמונה והתחילו מחדש את 3 השאלות" (or "נגמר הזמן! הסתכלו שוב על התמונה והתחילו מחדש את 3 השאלות") and a "חזור לתמונה" button back to Phase A.

## 7. Race Flow & Timer

- **Ready Screen (`ReadyScreen`):** After a valid `START` QR. Festive welcome, the team's first physical station name, a short "איך משחקים" note, and a prominent **"התחל מרוץ!"** button.
- **Race timer:** "התחל מרוץ!" saves `raceStartTimeMs` (epoch ms). Elapsed time is always computed from that timestamp, so it stays correct when the app is backgrounded or closed. Displayed as `MM:SS` (or `HH:MM:SS` from one hour), together with "שלב X מתוך 7", in a header strip on every active station, transition and run-to-guide screen.
- **Station Transition Screen (`StationTransitionScreen`):** After every completed station (AI, puzzle or Guide Pass). Check badge + "כל הכבוד! עברתם את [שם התחנה]", then:
    - Steps 1–5: "היעד הבא שלכם: [שם התחנה הבאה] — גשו לתחנה הפיזית!"
    - After the 6th circular station: "סיימתם את כל 6 התחנות! גשו עכשיו למדריך המרכזי לקבל את חבילת 15 קלפי האותיות למשימת הגמר."
    - A large "המשך לתחנה הבאה" button advances `currentStepIndex`. Being on this screen is persisted (`stationCompleted`).
- **Run to Guide Screen (`RunToGuideScreen`):** After Station 5. The timer keeps running (large live display) with the header "סיימתם את כל המשימות! רוצו עכשיו למדריך כדי לעצור את הטיימר ולסיים את המירוץ!" and a "סריקת מדריך לעצירת הטיימר" button that scans `GUIDE|PASS` (Admin Mode can simulate it). Only then are `raceEndTimeMs` and the frozen `raceElapsedMs` saved and the Victory Screen shown.
- **Victory Screen:** Lightweight fireworks / sparkles animation (`CustomPainter` + `AnimationController`; static when the system's reduce-animations setting is on), "הצלחתם את כל המירוץ!", and a highlighted card with the official final race time. The Settings gear stays available so an admin can reset for the next team.

## 8. Platforms: Android + Mobile Web

- **Targets:** Android (native) and Flutter Web for mobile browsers (iOS Safari, Android Chrome). `web/index.html` is `<html lang="he" dir="rtl">` with a Hebrew title and a mobile viewport (`viewport-fit=cover`, no pinch-zoom; the app has its own font-size setting).
- **Keep the page DOM LTR:** `web/index.html` sets `body { direction: ltr; }`. Flutter positions its DOM (including platform views such as the QR scanner's `<video>`) assuming LTR; inheriting `dir="rtl"` placed the camera preview off-screen (black scanner). The app's RTL comes from Flutter's `Directionality`, not the page.
- **QR scanner on Web:** the camera keeps running when the page merely loses focus (permission popup, touching the video); it stops only when the tab/app is backgrounded and restarts on return. After each start a health check restarts the camera (up to twice) if no video frames arrive. A "החלפת מצלמה" button re-opens the camera, a Hebrew placeholder replaces the black loading box, and errors show a Hebrew message with "נסה שוב".
- **No `dart:io` on Web:** `lib/` imports `dart:io` / `path_provider` only in `station1_photo_store_io.dart`, selected by a conditional import (`if (dart.library.io)`). Network errors are handled via `http.ClientException`, which covers both native sockets and browser fetch failures.
- **Station 1 photos:** On Android, saved as files in the app documents directory (survive restarts). On Web, kept in memory for the browser session only — raw images are never written to `shared_preferences` / `localStorage` (≈5MB quota). Each letter's status and word are still persisted, so after a page reload approved letters stay approved and only un-approved photos are retaken. All photo previews render from bytes (`Image.memory`).
- **Camera:** `image_picker` (`maxWidth: 1024`, `imageQuality: 75`) and `mobile_scanner` both work in mobile browsers; `ImagePicker.retrieveLostData()` is called on Android only. Camera access in browsers requires the app to be served over **HTTPS**.
- **Build:** `flutter build web --release` → `build/web/` (static files; any HTTPS static host). Serve from a sub-path with `--base-href /path/`.
- **Race clock on Web:** never use `1 << n` with `n >= 32` (web ints shift as 32-bit: `1 << 52 == 0`, which froze every race time at 00:00). A test fails if such a shift appears in `lib/`.
- **Sound & vibration (`lib/services/feedback_service.dart`):** cues for QR scan, success (correct answer / approved photo / station complete), error (wrong answer / timeout / rejected photo) and a Victory fanfare. Web: tones synthesized with the Web Audio API (no audio files) and `navigator.vibrate` (Android Chrome; iOS Safari has no Vibration API and degrades silently). The `AudioContext` is created/resumed on the first tap (global pointer-up listener, plus "התחל מרוץ!" and the scan button) to satisfy mobile autoplay policies. Native Android/iOS: `HapticFeedback`.
