# GoldenHour AI — Project Documentation (README 2)

> **AI-Powered Emergency Coordination Platform for Road Crash Victims**
> Repository: https://github.com/santhoshbcse2025-dev/golden-hour-

---

## 1. Theme and Problem

- **Challenge Theme:** **Emergency Care that Saves Crash Victims**

### Problem Definition

In severe road traffic accidents, preventable deaths frequently happen during the first 60 minutes (**the "Golden Hour"**) because witnesses, dispatchers, ambulance crews, and hospitals operate over disconnected phone calls and manual handoffs:

1. **Regional-Language & Panic Friction:** Witnesses often speak regional languages (Tamil, Telugu, Hindi, or code-mixed English) under acute stress, delaying clear triage intake of injury severity and location.
2. **Lack of Safe Bystander First Aid:** Untrained witnesses hesitate to help—or apply unsafe home remedies—without immediate, clear, language-accessible instructions.
3. **Unassisted Solo Victims:** Lone two-wheeler riders, highway drivers, or elderly individuals alone at home may lose consciousness upon impact and cannot dial for help.
4. **Blind Hospital Routing:** Ambulances often head to the nearest hospital without checking ER status, ICU beds, specialists, or critical equipment (Cath Lab, Trauma OT, Burn Unit), leading to fatal secondary transfers.
5. **Unprepared Emergency Rooms:** Hospitals frequently learn about critical trauma arrivals only at the gate, leaving no lead time to ready trauma bays or specialists.

---

## 2. Solution Overview

**GoldenHour AI** is a centralized, four-portal emergency coordination platform that connects every stakeholder in the rescue chain through a single **FastAPI + PostgreSQL** backend:

| Portal                                                                             | Users                               | What It Does                                                                                                                                                                                                                                                              |
| ---------------------------------------------------------------------------------- | ----------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Mobile App — Bystander Mode** (`GoldenHour_AI/bystander_app/`)          | Witnesses & bystanders              | Voice/text reporting in **Tamil, Telugu, Hindi, and English** with live GPS, AI triage extraction, **validated illustrated first aid**, native regional **Read Aloud** audio, and live status tracking.                                                 |
| **Mobile App — Non-Bystander Mode** (`GoldenHour_AI/bystander_app/`)      | Solo drivers & people alone at home | Monitors Android **Accelerometer & Gyroscope** for severe impact/fall spikes, opens a **3-second cancel countdown**, and if uncancelled, auto-alerts the Dispatcher with GPS and triggers a pre-filled **Family SMS**.                                  |
| **Unified Web Portal — Dispatcher Command** (`GoldenHour_AI/web_portal/`) | Emergency dispatchers               | Displays live incoming phone reports on an interactive **Leaflet** map, filters & ranks hospitals by ICU/equipment/specialty + ETA, lets a **human dispatcher** approve the hospital & ambulance, and generates printable **Dispatch Summary Reports**. |
| **Unified Web Portal — Ambulance Driver** (`GoldenHour_AI/web_portal/`)   | Ambulance drivers & paramedics      | Registers **Ambulance Name, Van ID, unit type (ALS/BLS), and live GPS**, displays pickup-to-hospital routes with Google Maps navigation links, and pushes real-time mission status updates.                                                                         |
| **Unified Web Portal — Hospital Staff** (`GoldenHour_AI/web_portal/`)     | Hospital ER administrators          | Registers hospital details & location via map click or GPS, edits live **ER status, ICU beds, general beds, and doctors on duty**, and triggers automatic **`<= 1.0 km` Pre-Arrival Alerts**.                                                               |

> **Note:** Earlier standalone prototypes remain in `GoldenHour_AI/dispatcher_dashboard/` (port `5173`) and `GoldenHour_AI/ambulance_dashboard/` (port `5174`), while `GoldenHour_AI/web_portal/` (port `5175`) is the unified 3-role portal.

---

## 3. How It Works

### Architecture

```text
+-------------------------------------------------------------------+
|               MOBILE APP (Flutter - Android & Web)                |
|  Bystander Mode: Voice/Text (EN/TA/TE/HI) + GPS + First-Aid TTS   |
|  Non-Bystander Mode: Accel/Gyro Guard + 3s Cancel + Family SMS    |
+---------------------------------+---------------------------------+
                                  | HTTPS / HTTP REST API
                                  v
+-------------------------------------------------------------------+
|          CENTRALIZED BACKEND (Python FastAPI + SQLAlchemy)        |
|  - /emergency/*   : Incident creation, retrieval, status updates  |
|  - /bystander/*   : STT, Gemini triage, First-Aid KB, TTS,        |
|                     Auto-SOS endpoint                             |
|  - /dispatcher/*  : Hospital & ambulance ranking, dispatch,       |
|                     summary report generation                     |
|  - /ambulance/*   : Driver login, GPS updates, active assignment  |
|  - /hospital/*    : Hospital login, live resources, <= 1 km alert |
+---------------------------------+---------------------------------+
                                  | SQLAlchemy ORM
                                  v
+-------------------------------------------------------------------+
|                POSTGRESQL DATABASE (Render Managed)               |
|  Tables: emergencies | ambulances | hospitals                     |
+---------------------------------+---------------------------------+
                                  ^ Polling Sync (4s - 5s)
+-------------------------------------------------------------------+
|          UNIFIED WEB PORTAL (React 19 + Vite + Leaflet)           |
|  Splash Screen -> Role Picker -> Dispatcher | Driver | Hospital   |
+-------------------------------------------------------------------+
```

### Core Components & Algorithms

1. **Multilingual Voice & Triage Pipeline (`backend/services/ai_service.py`):**

   - **Speech-to-Text (`transcribe_audio`):** Attempts OpenAI Whisper (`whisper-1`, 10s timeout) and falls back automatically to **Gemini Audio Transcription** (`gemini-3.5-flash-lite`, 20s timeout) if OpenAI fails or lacks credits.
   - **Structured Extraction (`extract_emergency_details`):** Calls `gemini-3.5-flash-lite` (`store=False`) inside a non-blocking `ThreadPoolExecutor` with a hard **6.0-second** wall-clock cap to extract `emergency_type`, `patient_condition`, `injury_details`, `severity`, and `detected_language`. If Gemini times out or errors, it falls back instantaneously to `_fallback_extract()` (deterministic keyword matching).
   - **Regional Speech Synthesis (`synthesize_speech`):** Calls `gemini-3.8-flash-tts` (`v1beta`, 25s timeout) to return native WAV audio in `en`, `ta`, `te`, or `hi`, so browsers lacking regional OS voice packs still play full instructions aloud. On Flutter Web, audio plays directly via `HTMLAudioElement` (`lib/services/web_audio_player_web.dart`); device TTS (`flutter_tts`) acts as fallback.
2. **Validated First-Aid Knowledge Base (`backend/services/first_aid_service.py`):**

   - AI **never** generates free-form medical instructions.
   - Emergency text is matched deterministically by keyword to **6 curated categories** (`bleeding`, `cardiac_arrest`, `burns`, `choking`, `fracture`, and `general_emergency` fallback), each containing verified steps and "Do Not" warnings in **English, Tamil, Telugu, and Hindi** (`source: "validated_first_aid_kb"`).
3. **Non-Bystander Crash & Fall Detection (`android/.../MainActivity.kt`, `lib/services/sensor_service.dart`, `lib/screens/non_bystander_panel.dart`):**

   - Native Android `SensorManager` listens to `TYPE_ACCELEROMETER` and `TYPE_GYROSCOPE` and streams vectors over `EventChannel("com.goldenhourai.bystander_app/sensors")`.
   - Computes total g-force (`sqrt(ax^2 + ay^2 + az^2) / 9.81`) and angular rotation (`sqrt(gx^2 + gy^2 + gz^2)`).
   - Trigger thresholds: **g-force >= 2.5 g** OR **rotation >= 3.5 rad/s** (plus a **Simulate Crash / Fall Impact** button for web/demo testing).
   - Displays a **3-second cancel countdown** (*"I'M OK — CANCEL SOS"*). If uncancelled, calls `POST /bystander/auto-sos` (severity `critical`, type `auto_crash_or_fall`) and invokes Android `MethodChannel("com.goldenhourai.bystander_app/sms")` (`smsto:`) with a Google Maps GPS link.
4. **Capability-Aware Hospital Recommendation Engine (`backend/services/hospital_service.py`):**

   - Combines live PostgreSQL `hospitals` (`is_simulated: false`) and 10 simulated Chennai hospitals (`is_simulated: true`).
   - **Stage 1 (Filter):** Requires `er_available == True`, `general_beds_available > 0`, and `icu_beds_available > 0` when severity is `high` or `critical`.
   - **Stage 2 (Weighted Score):**
     - Proximity (Haversine distance, ~30 km/h urban ETA, min 4 min): `max(0, 35 - dist_km * 1.1)`
     - Specialty match: `30` if matched, else `8`
     - Equipment match ratio (`Cath Lab`, `CT Scan`, `MRI`, `Ventilator`, `Trauma OT`, `Burn Unit`, `Blood Bank`, `Defibrillator`): up to `20`
     - Capacity (`icu_beds_available * 0.9 + doctors_on_duty * 0.25`): capped at `15`
     - Live DB registration bonus: `+6`
   - **Human-in-the-Loop:** Flags the top match as `recommended: true`, but requires explicit dispatcher confirmation via `POST /dispatcher/emergencies/{emergency_id}/dispatch`.
5. **Ambulance Assignment & `<= 1.0 km` Pre-Arrival Alert (`backend/services/ambulance_service.py`, `backend/routes/hospital.py`):**

   - Ranks available live registered (`+25` live bonus) and simulated units by proximity and ALS/BLS capability (`+20` ALS bonus for `high`/`critical`, else `+8`).
   - `GET /hospital/{hospital_id}/incoming` computes live Haversine distance from the assigned ambulance's GPS to the hospital and sets `pre_arrival_alert: true` whenever `ambulance_distance_km <= 1.0`.

### Key API Endpoints

| Method                         | Endpoint                                                                                   | Purpose                                                                                                                                           |
| ------------------------------ | ------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| `GET`                        | `/health`, `/health/db`                                                                | Service & PostgreSQL connectivity checks                                                                                                          |
| `POST`                       | `/emergency/report`                                                                      | Create a structured emergency record                                                                                                              |
| `GET`                        | `/emergency`, `/emergency/{emergency_id}`                                              | List / retrieve emergency records                                                                                                                 |
| `PATCH`                      | `/emergency/{emergency_id}/status`                                                       | Update status (`reported` -> `dispatched` -> `en_route` -> `on_scene` -> `transporting` -> `arrived` -> `resolved` / `cancelled`) |
| `POST`                       | `/bystander/report-text`, `/bystander/report-voice`                                    | AI triage extraction + DB save + validated first aid                                                                                              |
| `GET`                        | `/bystander/first-aid`                                                                   | Fetch validated first-aid steps by language                                                                                                       |
| `POST`                       | `/bystander/tts`                                                                         | Regional-language WAV speech synthesis                                                                                                            |
| `POST`                       | `/bystander/auto-sos`                                                                    | Non-Bystander automated crash/fall SOS + SMS payload                                                                                              |
| `GET`                        | `/dispatcher/hospitals`, `/dispatcher/ambulances`                                      | List live + simulated hospitals and ambulances                                                                                                    |
| `GET`                        | `/dispatcher/emergencies/{id}/recommendations`                                           | Ranked hospital and ambulance recommendations                                                                                                     |
| `POST`                       | `/dispatcher/emergencies/{id}/dispatch`                                                  | Approve assignment and generate summary report                                                                                                    |
| `GET`                        | `/dispatcher/emergencies/{id}/summary`                                                   | Retrieve structured dispatch summary report                                                                                                       |
| `POST` / `PATCH` / `GET` | `/ambulance/login`, `/ambulance/{van_id}/location`, `/ambulance/{van_id}/assignment` | Driver registration, GPS updates, and active mission                                                                                              |
| `POST` / `PATCH` / `GET` | `/hospital/login`, `/hospital/{id}/resources`, `/hospital/{id}/incoming`             | Hospital registration, live bed updates, and `<= 1 km` alerts                                                                                   |

### Database Tables (PostgreSQL via SQLAlchemy)

- **`emergencies`:** `emergency_id`, `emergency_type`, `patient_condition`, `injury_details`, `latitude`, `longitude`, `severity`, `status`, `assigned_hospital_id`, `assigned_hospital_name`, `assigned_ambulance_id`, `assigned_eta_minutes`, `created_at`
- **`ambulances`:** `ambulance_id` (Van ID PK), `ambulance_name`, `vehicle_number`, `unit_type`, `latitude`, `longitude`, `status`, `is_simulated`, `updated_at`
- **`hospitals`:** `hospital_id` (PK), `name`, `area`, `latitude`, `longitude`, `er_available`, `icu_beds_available`, `general_beds_available`, `specialties` (JSON), `equipment` (JSON), `doctors_on_duty`, `specialists_on_duty` (JSON), `phone`, `is_simulated`, `updated_at`

---

## 4. Setup and Run

### Prerequisites

- **Python 3.11+**
- **Node.js 18+ & npm** (tested with Node `v24.19.0`, npm `11.17.0`)
- **Flutter SDK 3.44+** / Dart `3.12+` (installed at `C:\flutter\bin\flutter.bat`)
- **PostgreSQL** connection URL (Render PostgreSQL External URL for local dev, Internal URL on Render)
- API key: `GEMINI_API_KEY` (required for live AI extraction/TTS/audio fallback); `OPENAI_API_KEY` (optional, for Whisper `whisper-1`)

### Step 1: Configure & Run the FastAPI Backend (`http://localhost:8010`)

```powershell
cd "c:\projects\GOLDEN HOUR AI\GoldenHour_AI\backend"
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
Copy-Item .env.example .env
# Edit .env and set DATABASE_URL, GEMINI_API_KEY, optional OPENAI_API_KEY, CORS_ORIGINS=*
.\.venv\Scripts\python.exe -m uvicorn main:app --host 0.0.0.0 --port 8010 --reload
```

- Backend health: `http://localhost:8010/health`
- Database health: `http://localhost:8010/health/db`
- Swagger UI: `http://localhost:8010/docs`
- *(Note: use `localhost` or `127.0.0.1` in Windows browsers, not `0.0.0.0`.)*

### Step 2: Run the Unified Web Portal (`http://localhost:5175`)

```powershell
cd "c:\projects\GOLDEN HOUR AI\GoldenHour_AI\web_portal"
npm install
npm run dev
```

Open **`http://localhost:5175`** in Chrome (Splash Screen -> choose **Dispatcher Command**, **Ambulance Driver**, or **Hospital Staff**). Use the top-bar **API** button to change the backend URL when deployed.

### Step 3: Run the Flutter Bystander + Non-Bystander App

**Option A — Serve Web Build in Chrome (most reliable on Windows):**

```powershell
cd "c:\projects\GOLDEN HOUR AI\GoldenHour_AI\bystander_app"
C:\flutter\bin\flutter.bat build web --no-pub
python -m http.server 8080 --directory build\web
```

Open **`http://localhost:8080`** in Chrome.

**Option B — USB Android Phone:**

```powershell
adb devices
adb reverse tcp:8010 tcp:8010
cd "c:\projects\GOLDEN HOUR AI\GoldenHour_AI\bystander_app"
C:\flutter\bin\flutter.bat run --no-pub --dart-define=API_BASE_URL=http://127.0.0.1:8010
```

*(Android defaults to `http://127.0.0.1:8010` for `adb reverse`; tap the top-bar Server icon to switch to Wi-Fi LAN IP, Emulator `10.0.2.2:8010`, or your deployed Render URL.)*

### Cloud Deployment (Render + Vercel)

- **Backend (Render):** Blueprint at `GoldenHour_AI/render.yaml` (`rootDir: GoldenHour_AI/backend`, build `pip install -r requirements.txt`, start `uvicorn main:app --host 0.0.0.0 --port $PORT`, health check `/health`). Set `DATABASE_URL`, `GEMINI_API_KEY`, and `CORS_ORIGINS` in Render Environment Variables.
- **Unified Web Portal (Vercel):** Set Root Directory to `GoldenHour_AI/web_portal` and env var `VITE_API_BASE_URL=https://<your-render-service>.onrender.com`.

---

## 5. Data or Components

### Datasets & Registries (Prototype)

- **Simulated Chennai Hospital Registry (`backend/services/hospital_service.py`):** **10 facilities** anchored around Chennai Institute of Technology, Kundrathur (`12.9718, 80.0431`) — Sri Ramachandra Medical Centre, Saveetha Medical College Hospital, MIOT International, Dr. Rela Institute & Medical Centre, Hindu Mission Hospital, SRM Medical College Hospital, SIMS Hospital, Apollo Hospitals (Greams Road), Kilpauk Medical College Hospital, and Kundrathur Emergency Care & CHC. All marked `is_simulated: true`.
- **Simulated Ambulance Fleet (`backend/services/ambulance_service.py`):** **5 units** (`AMB-TN01-108` through `AMB-TN05-525`, ALS & BLS) stationed across Kundrathur, Porur, Tambaram, Chromepet, and Guindy. All marked `is_simulated: true`.
- **Validated First-Aid Knowledge Base (`backend/services/first_aid_service.py`):** 6 categories (`bleeding`, `cardiac_arrest`, `burns`, `choking`, `fracture`, `general_emergency`) localized into **4 languages** (`en`, `ta`, `te`, `hi`).
- **Bundled Visual Assets (`GoldenHour_AI/bystander_app/assets/images/`):**
  `hero_ambulance.jpg`, `first_aid_bleeding.jpg`, `first_aid_cardiac.jpg`, `first_aid_burns.jpg`, `first_aid_choking.jpg`, `first_aid_fracture.jpg`, `golden_hour_logo.png` (also copied to `web_portal/public/golden_hour_logo.png` and Android/Web launcher icons).

### Software Stack & Key Dependencies

| Layer                    | Packages / Technologies                                                                                                                                                                                                        |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Backend**        | `fastapi==0.115.6`, `uvicorn[standard]==0.34.0`, `sqlalchemy==2.0.36`, `psycopg2-binary==2.9.10`, `python-dotenv==1.0.1`, `google-genai>=3.8.0`, `openai>=1.58.0`, `python-multipart>=0.0.18`                  |
| **Web Portal**     | `react@^19.3.1`, `react-dom@^19.3.1`, `vite@^8.4.3`, `leaflet@^1.9.4`, `lucide-react@^1.93.0`                                                                                                                        |
| **Mobile App**     | Flutter `3.44.0` / Dart `3.12.0`, `http@^1.7.0`, `geolocator@^14.2.0`, `record@^7.2.0`, `flutter_tts@^4.2.5`, `path_provider@^2.1.6` + native Android `SensorManager` & SMS `MethodChannel`/`EventChannel` |
| **Maps & Hosting** | OpenStreetMap tiles (via Leaflet — no paid Maps key required), Render (FastAPI + PostgreSQL), Vercel (React Web Portal)                                                                                                       |

### Hardware & Rough Pilot Cost Estimate

No dedicated vehicle hardware is required—the system runs on existing citizen and driver smartphones.

| Component                                    | Hackathon / Prototype Tier          | City-Scale Pilot (Monthly Estimate)   |
| -------------------------------------------- | ----------------------------------- | ------------------------------------- |
| Dedicated Vehicle / IoT Hardware             | None (smartphone sensors used)      | INR 0                                 |
| FastAPI Hosting + Managed PostgreSQL         | Render Free / Starter Tier          | INR 1,500 – 2,500                    |
| React Web Portal Hosting                     | Vercel Hobby / Pro                  | INR 0 – 1,500                        |
| Gemini AI (Extraction, STT Fallback, TTS)    | Gemini Free / Pay-as-you-go         | INR 500 – 1,000                      |
| OpenStreetMap / Leaflet Map Tiles            | Free (public OSM tiles)             | INR 0                                 |
| **Total Estimated Monthly Pilot Cost** | **Low / Free-Tier Prototype** | **~INR 2,000 – 5,000 / month** |

---

## 6. Results

### Verified Functional & Build Checks

| Check                                              | Test Condition                                                                                                                  | Observed Result                                                                                                                              |
| -------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| **DB Connectivity**                          | `GET /health/db` against Render PostgreSQL                                                                                    | `{"status":"ok","database":"connected"}`                                                                                                   |
| **Emergency CRUD & Validation**              | `POST /emergency/report`, `GET /emergency`, `GET /emergency/1`, `PATCH /emergency/1/status`, invalid payload/ID         | Created `emergency_id: 1`, updated to `dispatched`; invalid latitude -> `422`, missing ID -> `404`, invalid status -> `422`        |
| **Validated First-Aid Lookup**               | `GET /bystander/first-aid?emergency_type=burns&language=hi`                                                                   | `category=burns`, `source=validated_first_aid_kb`, `steps=4`                                                                           |
| **Missing AI Key Handling**                  | `POST /bystander/report-text` without `GEMINI_API_KEY`                                                                      | Clean HTTP `503` (no server crash)                                                                                                         |
| **Gemini Extraction (Live)**                 | Direct extraction on `"Bike accident near Guindy, rider is conscious with heavy bleeding on left leg"`                        | Returned structured JSON (`road_accident`, `Conscious`, `Heavy bleeding on left leg`, `high`, `en`)                                |
| **End-to-End `/bystander/report-text`**    | With 6s non-blocking timeout + fallback + Render PostgreSQL insert                                                              | Completed in **12,818 ms** (`emergency_id=5`, `road_accident`, `bleeding`)                                                       |
| **Regional TTS (`gemini-3.8-flash-tts`)**  | Tamil first-aid sentence on `v1beta`                                                                                          | Returned **147,440 bytes** of WAV audio                                                                                                |
| **Dispatcher Recommendation & Dispatch**     | `lat=12.9718, lng=80.0431` (CIT Kundrathur) + `emergency_id=1`                                                              | Returned 10 hospitals (nearest: Kundrathur CHC at `6.53 km`); ranked Apollo Hospitals + `AMB-TN05-525`; updated status to `dispatched` |
| **Ambulance Driver Registration**            | `POST /ambulance/login` (`TN-TEST-001`) + `GET /ambulance/TN-TEST-001/assignment`                                         | Returned `LOGIN_ID=TN-TEST-001`, `HAS_ASSIGNMENT=False`                                                                                  |
| **Hospital `<= 1.0 km` Pre-Arrival Alert** | Live hospital + ambulance `0.41 km` away + dispatched emergency                                                               | `INCOMING=1`, **`ALERTS=1`**, `DIST_KM=0.41`                                                                                     |
| **Web Portal Production Build**              | `npm run build` in `GoldenHour_AI/web_portal/`                                                                              | Built cleanly in **1.21 s** (`dist/` generated)                                                                                      |
| **Flutter Analysis, Test & Web Build**       | `flutter analyze --no-pub`, `flutter test --no-pub` (with `NO_PROXY=127.0.0.1,localhost`), `flutter build web --no-pub` | `No issues found!`, `1/1` widget test passed, web bundle compiled in `207.0 s`                                                         |

### Where It Fails & Known Limitations

1. **OpenAI Whisper Credits Exhausted (`429`):** Testing `whisper-1` (and OpenAI TTS) with the current `OPENAI_API_KEY` returned `RateLimitError: 429 - You have no credits remaining`. Fixed in code via automatic Gemini Audio Transcription fallback (`gemini-3.5-flash-lite`), but Whisper itself will fail until credits are added.
2. **External AI Latency / Transient Outages:** `gemini-4-hydrogen` returned `503` high-demand errors during testing; `gemini-3.5-flash-lite` also saw occasional timeouts/disconnects under slow internet. The 6-second timeout prevents UI hangs, but falls back to simple keyword matching (`_fallback_extract`), which handles fewer languages/nuances than Gemini.
3. **Browser-Only Regional TTS Gaps:** Windows Chrome lacks Tamil/Telugu voices by default in `speechSynthesis`, requiring backend `POST /bystander/tts` (which adds latency and needs internet).
4. **Gemini Audio Transcription on Silent/Noisy Clips:** Testing `_transcribe_with_gemini` with a 1-second silent WAV returned `'00:00'` rather than an empty string—silent/corrupted uploads should be validated further in production.
5. **Android SMS Requires User Confirmation:** `Intent.ACTION_SENDTO` (`smsto:`) opens the SMS app pre-filled rather than silently sending in the background; true zero-tap automated SMS requires an enterprise gateway (e.g., Twilio/MSG91).
6. **Non-Bystander Sensors on Web & False Positives:** Live Accelerometer/Gyroscope streaming is implemented natively for Android only (Chrome uses the **Simulate Crash / Fall Impact** button), and impact detection alone (without GPS speed-drop fusion) relies on the 3-second cancel window to filter out dropped phones.
7. **Render Free Tier Cold Start & Local Network Setup:** Render Free sleeps when idle (cold starts take ~30–50s, and initial DB wake-up took >20s in local tests). On local USB runs, `adb reverse` resets whenever the cable reconnects, causing `ClientException` / `Connection refused`.
8. **Simulated Inventory & Polling:** Default hospital beds and backup ambulances are simulated, and real-time sync uses 4–10s HTTP polling rather than WebSockets.
9. **Flutter Web WASM Incompatibility:** `flutter build web` prints dry-run warnings from `flutter_tts-4.2.5` (`js_interop` casts), so builds use the standard JS web target rather than WASM.
10. **TLS / Proxy Environments:** Corporate/campus networks intercepting HTTPS caused `CERTIFICATE_VERIFY_FAILED` on `pub.dev` and `SEC_E_UNTRUSTED_ROOT` on GitHub, and `flutter test` required `NO_PROXY=127.0.0.1,localhost` to avoid a `403` WebSocket upgrade error.

---

## 7. Demo and Pitch Links

- **GitHub Repository:** https://github.com/santhoshbcse2025-dev/golden-hour-
- **Source Code Archive (Clean ZIP, no `.env`/secrets):** `GoldenHour_AI_Code_Repo.zip`
- **Pitch / Presentation Deck (PDF):** `GoldenHour_AI_Presentation.pdf`
- **Speaker Talking Script (PDF):** `GoldenHour_AI_Talking_Script.pdf`
- **Idea Description (Short PDF):** `GoldenHour_AI_Idea_Description.pdf`
- **Idea Submission Report (15-Page PDF, Times New Roman):** `GoldenHour_AI_Idea_Submission.pdf`
- **Demonstration Video (Google Drive):** `[Paste Google Drive demo video link here — set access to "Anyone with the link can view"]`

*(Screenshots / photos of the build can be added inside a `docs/screenshots/` folder and linked here.)*

---

## 8. Team

| Member (GitHub) | Role / What They Built                                                                                                    |
| --------------- | ------------------------------------------------------------------------------------------------------------------------- |
| santhosh        | Repository owner — `[Specify modules: e.g., Backend FastAPI, PostgreSQL, Flutter App, Web Portal, AI/TTS integration]` |
| goventhan       | `[Add exact contribution / role]`                                                                                       |
| jaiakash        | `[Add exact contribution / role]`                                                                                       |
| tamilmaran      | `[Add exact contribution / role]`                                                                                       |

*(Update the bracketed role descriptions above with your team's exact task breakdown before final submission.)*
