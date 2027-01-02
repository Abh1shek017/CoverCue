# CoverCue

An offline-first Flutter mobile workspace for insurance agents — scan paper policy documents, extract text on-device with OCR, and ask plain-language AI questions backed by verified, line-level highlighted citations.

- **Demo Video (4:45):** [Watch Demo on Google Drive](https://drive.google.com/file/d/1s8hhB6yqRw2Uu-uyhktCk_ACiiX2UUYZ/view?usp=drive_link)
- **Screenshots:** [Docs/mockups/](Docs/mockups/) (Light & Dark captures across Splash, Home, Scanner, Document Detail, AI Chat with Citations, and Settings)
- **Target Platform:** Android (physical device recommended for ML Kit camera scanning & OCR); iOS project scaffolded

### Preview

| Home (Light) | Home (Dark) | Citation Highlight | AI Answer & Citations |
| :---: | :---: | :---: | :---: |
| <img src="Docs/mockups/02_home_dashboard_light.jpg" width="180" alt="Home Dashboard Light" /> | <img src="Docs/mockups/03_home_dashboard_dark.jpg" width="180" alt="Home Dashboard Dark" /> | <img src="Docs/mockups/15_citation_highlight_dark.jpg" width="180" alt="Line-level Citation Highlight" /> | <img src="Docs/mockups/11_ai_chat_answer_citations_dark.jpg" width="180" alt="AI Chat Answer with Citations" /> |

---

## What It Does

1. **Multi-page paper scanning:** Uses Google ML Kit Document Scanner with automatic edge detection, cropping, flash, retake, and Android System Photo Picker gallery import.
2. **Storage-conscious image optimization:** Runs offline OCR against the original full-resolution scan when available, then saves a compressed JPEG (`1600px` max edge, quality `80%`, auto-orientation) plus a `360px` JPEG thumbnail locally under `covercue_media/<documentId>/`.
3. **On-device OCR & semantic chunking:** Extracts text blocks/lines with normalized `[ymin, xmin, ymax, xmax]` coordinates via Google ML Kit Text Recognition. Splits text into overlapping section chunks while separating distant page footers (`> 8%` vertical gap).
4. **Grounded AI answers with clickable proof:**
   - Retrieves relevant policy passages locally using a BM25-style ranker (with stopword filtering, heading weighting, and number/currency boosting).
   - Sends only those retrieved passages to **Gemini (`gemini-3.5-flash-lite`)** via Firebase AI Logic using strict JSON schema output.
   - Verifies every returned `chunkId` and `pageNumber` against the retrieved passages before displaying it — fabricated citations are stripped automatically.
   - Tapping a citation jumps directly to that page and highlights **only the matching OCR line(s)** using `BlendMode.multiply`, keeping dark scanned ink sharp underneath.
   - Includes **Copy** (answer + source page) and up to 3 contextual follow-up chips under the latest answer.
5. **Honest offline-first behavior:**
   - Documents, images, chunks, chats, and queued requests live locally in Hive CE.
   - In Airplane Mode, scans and OCR still complete offline. Questions asked offline persist with `Waiting for connection` and auto-send strictly once when connectivity returns (with manual **Sync / Retry** and **Cancel** controls).
6. **Built-in fictional sample policy:** One-tap **Load Sample Policy** creates `COVERCUE-DEMO-001` (*Sample Health Insurance Policy — Aarav Sharma*) with 3 locally rendered PNG pages and aligned highlight coordinates so reviewers can explore viewing, searching, and citations immediately.

---

## How to Run the App

### Prerequisites
- Flutter `3.50.3` / Dart `3.14.3` (stable)
- Android SDK `36`, Java `17`
- Physical Android phone (`minSdk 23`, Android 6.0+; recommended over an emulator because ML Kit Document Scanner uses Google Play Services camera APIs)

### 1. Clone & install dependencies
```bash
git clone https://github.com/Abh1shek017/CoverCue.git
cd CoverCue
flutter pub get
```

### 2. Optional: Connect Firebase (for live Gemini AI answers)
`android/app/google-services.json` is intentionally gitignored so private project config is never committed.

- **Without Firebase config:** The app automatically boots in **Local Demo Mode** — onboarding, scanning, offline OCR, storage, search, document viewing, sample policy, and local passage retrieval all work without crashing or faking AI answers.
- **With your own Firebase project (Android):**
  1. Register an Android app with package name **`com.app.covercue`** and download `google-services.json` into `android/app/google-services.json`.
  2. Enable **Authentication → Sign-in method → Anonymous**.
  3. Enable **AI Logic → Gemini Developer API** (uses `gemini-3.5-flash-lite`; no raw API key is stored in Dart code).
  4. In **App Check → Apps → `com.app.covercue`**, run the app in debug mode once, copy the debug token printed in logcat (`DebugAppCheckProvider`), and add it under **Manage debug tokens**. For release builds, configure **Play Integrity**.

### 3. Run & verify
```bash
flutter analyze
flutter test
flutter run
```

*(Automated suite: 20 unit and widget tests covering chunking, footer separation, single-line highlight matching, BM25 retrieval, citation verification, follow-up deduplication, offline queue idempotency/crash recovery, retry backoff, cancel sync, library OCR search, and core widgets.)*

---

## Engineering & Product Decisions

### What I Chose & Why

- **Offline-first local source of truth (`Hive CE` + disk JPEGs):**
  Insurance agents often sit in homes or offices with patchy reception. Persisting all records in Hive CE and images in app-private storage (`covercue_media/<id>/`) ensures scanning, OCR, search, and viewing work instantaneously without a login wall or network dependency. I used JSON map serialization inside Hive boxes instead of generated `TypeAdapter`s to avoid `build_runner` friction on Dart 3.14 and keep schemas simple to evolve.

- **Hybrid OCR + compression (original for OCR, compressed for disk):**
  High-megapixel phone scans easily reach 3–5 MB per page. I run ML Kit OCR on the full-resolution temp image (when still present) for maximum accuracy on small policy print, then compress stored pages via `flutter_image_compress` (`1600px` max edge, JPEG quality `80%`, `autoCorrectionAngle: true`) and generate `360px` thumbnails. Normalized `[0..1]` bounding boxes remain aligned regardless of resolution, cutting storage ~85–92%.

- **Local BM25 retrieval + strict citation verification before rendering:**
  Instead of dumping entire multi-page policies into an LLM prompt, a pure-Dart BM25-style retriever selects only the top relevant chunks (boosting numbers, currency amounts, and headings). Gemini must return structured JSON containing `chunkId`, `pageNumber`, `quotedText`, and `foundEvidence`. `CitationVerifier` rejects any citation that doesn't match a real retrieved chunk before the UI ever sees it — preventing hallucinated page references.

- **Tight per-line highlight matching with `BlendMode.multiply`:**
  Early builds highlighted the entire chunk's merged bounding box at 80% opacity, which obscured dark ink and stretched over blank space into page footers. I solved both issues: (1) `TextChunker` splits chunks when vertical blank gaps exceed `8%` of page height, and (2) `DocumentDetailScreen` matches the cited `quotedText` against individual OCR lines and paints highlights using `BlendMode.multiply` — turning white paper warm gold while keeping printed black ink sharp.

- **Firebase AI Logic + App Check + Anonymous Auth (no raw API keys):**
  Calling Gemini through `firebase_ai` with App Check (`AndroidDebugProvider` in debug, `AndroidPlayIntegrityProvider` in release) keeps API credentials completely out of source code and removes the need to build and host a custom backend server for v1.

- **Deterministic offline queue (`ans_<userMessageId>`):**
  Offline questions persist immediately as `Waiting for connection` and enqueue a `SyncOperation` with a deterministic assistant ID. Reconnect/launch/resume triggers run through a single-flight mutex with exponential backoff, crash recovery (`inProgress → pending`), and a manual **Cancel** button — preventing duplicate replies even if interrupted mid-flight.

- **Privacy-respecting permissions:**
  On Android 13+, `google_mlkit_document_scanner`'s gallery button opens Google Play Services' System Photo Picker (outside the app process), ignoring app-level `Limited` photo permissions. Rather than showing a misleading `READ_MEDIA_IMAGES` prompt that doesn't affect that picker, I removed `READ_MEDIA_IMAGES` on Android 13+ and kept only `CAMERA` (plus `READ_EXTERNAL_STORAGE` capped at `maxSdkVersion="32"` for legacy phones).

- **Feature-first architecture (`Presentation → Riverpod → Domain → Data`) & restrained design:**
  Clean separation keeps pure-Dart logic (`TextChunker`, `LocalPassageRetriever`, `CitationVerifier`, `SyncEngine`, search/sort) unit-testable without Flutter bindings or network mocks. Visually, I avoided generic blue/green fintech palettes in favor of **Espresso & Warm Gold** with bundled offline **Manrope** + **Inter** fonts and translucent gradient card slabs — calm and readable for kitchen-table conversations.

### What I Left Out (Intentionally)

- **Firestore cloud metadata backup (built, turned off):** I implemented `FirestoreSyncSource` behind `AppConstants.enableCloudBackup = false`. Leaving it off keeps the app genuinely local-first with zero background Firestore writes, timeouts, or console setup friction for a single-device workflow.
- **Email/password login wall & multi-device sync:** Anonymous Auth keeps first-run friction at zero so an interviewer or agent reaches scanning immediately.
- **Cloud Functions backend & `firebase_storage`:** Unnecessary infrastructure cost and complexity for v1 when on-device OCR, local storage, and Firebase AI Logic already cover the core loop securely.
- **Background OS jobs (`workmanager`) & external PDF import (`pdfrx`):** Deferred to keep the APK lean and focus reliability on camera scanning, offline OCR, and honest foreground/resume queueing.

### What I Would Improve With More Time

- **Better handling of paraphrased questions:** Right now passage search matches exact keywords. Adding simple synonym matching would help when a user asks the same thing in different words (e.g., *"hospital stay overseas"* matching *"international treatment"*).
- **Multi-document Q&A:** Allow asking comparison questions across multiple policies (e.g., Health vs. Top-Up coverage limits) while keeping citations clearly scoped per document.
- **Interactive highlight scroll-to-region & zoom:** Automatically pan and gently zoom the `InteractiveViewer` directly onto the highlighted clause on tall dense pages when opening a citation.
- **PDF export & client-ready sharing:** Export a clean summary card (plain-language answer + cropped highlighted snippet + disclaimer) for WhatsApp/email.
- **Encrypted local storage & optional cloud sync:** Enable encrypted Hive boxes (`HiveAesCipher` via Android Keystore / iOS Keychain) for sensitive client policies and offer opt-in encrypted cloud backup across devices.
- **External PDF import & richer table OCR:** Support importing multi-page insurer PDFs directly and parse structured benefit/premium tables more accurately.
- **Full iOS verification & CI release pipeline:** Add `GoogleService-Info.plist`, test camera/OCR flows on a physical iPhone, configure release signing, and run `flutter analyze` + `flutter test` in GitHub Actions.

---

## Project Structure

```text
lib/
  main.dart
  app/                           # Lifecycle auto-sync, GoRouter, Espresso & Gold theme
  core/                          # Constants, errors, Hive/file/compress/connectivity/
                                 # Firebase bootstrap/permissions, reusable UI widgets
  shared/models/                 # Shared enums
  features/
    onboarding/                  # First-launch welcome screen
    dashboard/                   # Home Dashboard + recent documents + demo loader
    scanner/                     # ML Kit scanner, 5-stage processing, OCR, TextChunker
    documents/                   # Library (title + OCR search), Detail viewer, demo seeder
    ai_assistant/                # Chat, Source References, BM25 retriever, CitationVerifier
    offline/                     # Queue repo, SyncEngine, SyncStatusBanner, dormant Firestore
    settings/                    # Theme, local storage stats, permissions, demo tools
```
