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
- **Endpoint:** `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$apiKey` (via `http` package).
- **Image Preprocessing:** Before sending, resize/compress captured images to max width `1024px` and JPEG quality `75` (using `image_picker` maxWidth/imageQuality).
- **Response Contract:** Prompt Gemini to return **strict JSON only**:
  ```json
  {"confidence": 85, "passed": true, "reason": "הסבר קצר בעברית"}