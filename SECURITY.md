# Security & Privacy Policy

## Architecture Privacy & Security Guarantees

**Expense Trace** is designed with an **offline-first, user-isolated data architecture**:

1. **Local-First Hive Storage & Guest Mode**:
   - Guest Mode stores transactions (`transactions` box), session state (`auth_box`), and preferences (`app_settings` box) exclusively on the user's device via Hive.
   - No cloud writes or external analytics calls occur in Guest Mode.
2. **Per-User Cloud Firestore Isolation**:
   - Authenticated Google/Firebase users store transactions scoped strictly under `users/{uid}/transactions` in Cloud Firestore.
   - Switching accounts or signing out clears local Hive caches (`transactions`, `cached_uid`, and `auth_box`) via `AuthService.signOut()` and `TransactionProvider` UID checks to prevent cross-account data leakage on shared devices.
3. **On-Device Receipt OCR**:
   - Receipt scanning in `OcrService` uses Google ML Kit (`google_mlkit_text_recognition`) directly on the device—receipt images are never uploaded to third-party LLM or OCR servers.
4. **No Hardcoded Demo Credentials or Fake Data**:
   - Legacy demo sessions are cleared on startup (`clearLegacyDemoSession()`), and empty accounts render clean zero states without dummy transactions or fake balances.
5. **Safe Destructive Actions**:
   - Cache clearing and full transaction wipes require explicit confirmation dialogs (`SafeDeleteDialog`) and support undo/restore where applicable.

## Firebase Configuration Notice
- Client-side Firebase identifiers (`google-services.json`, `lib/services/firebase_options.dart`) identify the Firebase project for client SDK initialization and rely on **Firebase Authentication** and **Cloud Firestore Security Rules** (`request.auth != null && request.auth.uid == uid`) to enforce server-side access control.
- Never commit Android release signing keystores (`.jks`, `.keystore`), service-account private keys, or `.env` secrets to the repository.

## Reporting a Vulnerability
Please report security issues privately via GitHub Security Advisories or by contacting the repository maintainer rather than opening a public issue with exploit details.
