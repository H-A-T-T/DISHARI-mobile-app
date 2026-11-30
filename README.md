# Dishari Mobile App (দিশারী)

A citizen service portal and AI assistant built with Flutter and Provider.

## Backend & Configuration

The mobile app connects to the Dishari backend service using compile-time environment configuration via `EnvConfig`. Secrets and URLs are no longer loaded from bundled `.env` assets to avoid leaking credentials inside the APK.

### Configuring via `--dart-define`

You can pass configuration variables at build or run time:

```bash
# Run against local backend (Android Emulator)
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api

# Run against local backend (Desktop / Web / iOS Simulator)
flutter run --dart-define=API_BASE_URL=http://localhost:5000/api

# Run against deployed production backend
flutter run --dart-define=API_BASE_URL=https://api.dishari.gov.bd/api

# Optional: Provide direct Gemini API key for local fallback (default routes via backend endpoint)
flutter run --dart-define=GEMINI_API_KEY=your_gemini_api_key

# Optional: Custom Gemini model fallback cascade (comma-separated)
flutter run --dart-define=GEMINI_MODELS=gemini-2.5-flash,gemini-2.0-flash,gemini-1.5-flash
```

> **Note on Client-Side Keys:** Any API key passed via `--dart-define` into the mobile build is compiled into the APK and can be extracted by decompilation. For secure production use, all third-party AI keys should reside strictly on the server and be proxied via `/api/chat/jonobondhu`.

### Automatic Platform Fallbacks
If `--dart-define=API_BASE_URL=...` is omitted, the app automatically defaults to:
- **Android Emulator**: `http://10.0.2.2:5000/api`
- **Web / Desktop / iOS**: `http://localhost:5000/api`

---

## Document OCR Reliability & Optimization

- **Single Host Endpoint**: Document OCR requests are sent directly to `$baseUrl/documents/scan-ocr`. Sequential host guessing and hardcoded cloud fallbacks have been removed.
- **Server Warm-up**: The app sends an asynchronous `GET /api/health` ping at application start and immediately prior to document scans to mitigate cold-start latency.
- **Image Optimization**: Images are automatically prepared before upload via `ImageUtils.prepareImageForUpload(file)`:
  - Constrained to a max long-edge of 1600px.
  - JPEG quality ~80.
  - Target payload under 1.5 MB.
- **Progressive Feedback**: Scans feature a 60-second timeout, a single automatic retry on timeout, and user-facing status indicators ("সার্ভার প্রস্তুত হচ্ছে…").
- **Manual Entry Fallback**: If the server or client returns `document_skeleton` or `client_document_skeleton`, the app opens the fields with an explicit manual entry message rather than presenting it as a successful automated scan.
