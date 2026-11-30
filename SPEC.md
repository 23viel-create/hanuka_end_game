# Hanukkah Scavenger Hunt App — Technical Specification (Flutter / Android)

## 1. Overview
A Hebrew (RTL) Android mobile application built in Flutter that guides teams through a 7-station Hanukkah scavenger hunt. The app minimizes manual supervision by using **Gemini 2.5 Flash** for image verification, deterministic logic for puzzles, and a **Guide QR Pass** fallback for any station.

## 2. Core Architecture & Navigation Flow
- **Language & Direction:** Hebrew (`he`), strictly RTL (`Directionality(textDirection: TextDirection.rtl)`).
- **Fixed Circular Order (First 6 Stations):** `[4, 1, 2, 7, 3, 6]`
- **Final Station (7th step for all teams):** Station `5` (always unlocked only after completing all 6 circular stations).
- **Progression Logic:**
    1. App starts on the **Start Scan Screen** (unless saved state exists in `shared_preferences`).
    2. Team scans a `START` QR code containing their starting station ID (one of `4, 1, 2, 7, 3, 6`), their secret `groupWord` (for Station 5), and their Gemini `apiKey`.
    3. `stepIndex` runs from `0` to `5` along the circular array starting from the index of `startStation`.
    4. At `stepIndex == 6`, the app opens **Station 5 (Final)**.
    5. Completing Station 5 opens the **Victory Screen**.
- **State Persistence (`shared_preferences`):** Persist `startStation`, `groupWord`, `apiKey`, `currentStepIndex` (0..6), `isFinished`, `fontScale` (default `1.0`), and in-progress Station 1 photos/status so accidental app closure never loses progress.

## 3. QR Code Protocol (`|` delimited)
All QR scanning uses `mobile_scanner`.
1. **Start QR:** `START|<startStationId>|<groupWord>|<apiKey>`
    - Example: `START|4|חנוכה|AIzaSy...`
    - Valid `startStationId`: `4`, `1`, `2`, `7`, `3`, `6`.
2. **Guide Override QR:** `GUIDE|PASS`
    - Immediately completes the current station and advances to the next step.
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
    - **Jump to Station:** Direct buttons for Stations `1`–`7`, Start Screen, and Victory Screen.
    - **Manual Start Config:** Dropdown to pick `startStation` (`4, 1, 2, 7, 3, 6`), `groupWord` (`חנוכה`, `מכבים`, `מלחמה`, `חשמונאי`, `שלהבת`), and text field for `apiKey` (allows full testing without printing QR codes).
    - **Simulate Guide Pass:** Button to pass the current station immediately without scanning.
    - **Reset Progress:** Clears saved game state and returns to Start Screen.

## 6. The 7 Stations

- **Station 1 — צילום לפי אותיות (`חנוכה`):**
    - 5 slots corresponding to the letters `ח`, `נ`, `ו`, `כ`, `ה`.
    - For each slot: user captures a photo via camera and enters a Hebrew word describing what they photographed.
    - AI verifies: (a) the described object is clearly visible in the photo, and (b) the Hebrew word starts with the target letter.
    - Station completes when all 5 letters pass (or via Guide QR).
- **Station 2 — 5 סביבונים מסתובבים:**
    - Instructions: Spin 5 dreidels simultaneously and photograph them standing/spinning.
    - AI verifies 5 upright/spinning dreidels (`>= 60%`). Prominent Guide QR button.
- **Station 3 — מגדל 44 כוסות:**
    - Instructions: Build a cup tower of 44 cups representing the candles lit each night of Hanukkah.
    - AI verifies a tall cup tower (`>= 60%`). Prominent Guide QR button.
- **Station 4 — חנוכייה עם מקלות סושי:**
    - Instructions: Place 8 candles + Shamash into a Hanukkiah using chopsticks (guide supervises).
    - Photo capture + AI verifies a Hanukkiah with 8 candles and a Shamash (`>= 60%`), plus Guide QR button.
- **Station 5 (FINAL) — חידת השמש והברקודים (Deterministic, No AI):**
    - Displays a Hanukkah riddle story containing the 5 possible group words (`חנוכה`, `מכבים`, `מלחמה`, `חשמונאי`, `שלהבת`), ending with the hint: "תזכרו שמותר להשתמש רק בשמש".
    - Team receives 15 letter QR cards from the guide, finds their `groupWord`, types it into a text field, and clicks "סרוק את הברקוד".
    - Validation: typed word (trimmed) == `groupWord` AND scanned QR == `LETTER|<middleCharOfGroupWord>`.
    - Middle letters: `חנוכה`->`ו`, `מכבים`->`ב`, `מלחמה`->`ח`, `חשמונאי`->`ו`, `שלהבת`->`ה`.
    - Guide QR fallback also supported.
- **Station 6 — נר קשור בתוך בקבוק:**
    - Instructions: Tie a candle to a team member and lower it into a bottle; photograph the candle suspended inside the bottle.
    - AI verifies a candle inside a bottle (do not require the thin string to be visible) (`>= 60%`). Guide QR fallback.
- **Station 7 — באנו חושך לגרש (Quiz, No AI):**
    - Data stored in a dedicated, easy-to-edit file `lib/data/station7_questions.dart` with 10 Hebrew visual-memory questions about the image (4 multiple-choice options each) and the image asset (`assets/images/hanukkah_quiz.jpg`).
    - Phase A: Display the image full-width with a button "התחל שאלות".
    - Phase B: Hide the image. Present 3 random non-repeating questions in a row, each with a 10-second countdown timer.
    - If all 3 are answered correctly -> station complete.
    - If any answer is wrong or timer hits 0 -> show brief failure message and return to Phase A (viewing the image again).
