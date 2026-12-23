# Architecture & Module Reference

This document details the internal architecture, state management, persistence synchronization, on-device OCR pipeline, and UI structure of **Expense Trace**.

---

## 1. Component Overview

1. **Application Entry & Auth Routing (`lib/main.dart`)**
   - Initializes Hive (`TransactionAdapter`, `TransactionTypeAdapter`, `PaymentTypeAdapter`), opens `transactions` and `auth_box`, and initializes Firebase (`DefaultFirebaseOptions.currentPlatform`).
   - Registers `TransactionProvider` (`lazy: false`) and `ThemeProvider` via `MultiProvider`.
   - `AuthWrapper` displays the animated `SplashScreen`, cleans up any legacy demo sessions (`clearLegacyDemoSession()`), checks active local/Firebase sessions or attempts silent Google Sign-In on mobile, and routes to `MainNavigationScreen` or `LoginScreen`.

2. **State Management (`lib/utilities/transaction_provider.dart`)**
   - Central `ChangeNotifier` managing the active transaction list, monthly budget (`monthlyBudget`), active currency (`CurrencyFormatter`), AI auto-categorization flag (`isAiAutoCategorizeEnabled`), and sync state (`isSyncing`, `hasFirestoreData`).
   - Enforces UID-based cache isolation (`cached_uid` in Hive `app_settings`) and automatically migrates local Guest transactions to Cloud Firestore upon signing in (`syncAfterLogin`).

3. **Dual-Layer Persistence (`lib/services/hive_service.dart` & `lib/services/firestore_service.dart`)**
   - **Local (`HiveService`)**: Fast synchronous/async local reads & writes in `transactions` (`Box<Transaction>`) and `app_settings` (`monthly_budget`, `currency_code`, `ai_auto_categorize`, `cached_uid`).
   - **Cloud (`FirestoreService`)**: Streams `users/{uid}/transactions` ordered by `date` descending with `isFromCache` metadata awareness, soft-delete filtering (`deletedAt == null`), and fallback `Source.server` / `Source.serverAndCache` fetches.

4. **Authentication (`lib/services/auth_service.dart`)**
   - Supports **Google Sign-In + Firebase Auth** and **Guest Mode** (persisted locally in `auth_box`).
   - On `signOut()`, disconnects Google Sign-In, signs out of Firebase Auth, and clears `auth_box`, `transactions`, and `cached_uid`.

5. **On-Device Receipt OCR (`lib/services/ocr_service.dart` & `lib/view/receipt_scanner_screen.dart`)**
   - Captures via camera or gallery (`image_picker`) and processes text on-device using `google_mlkit_text_recognition`.
   - Scores numeric candidates (`_AmountCandidate`) using bounding-box height, currency markers, standalone layout, and negative context penalties (filtering out bank/account/ID numbers).
   - Infers category (`OcrService.inferCategory`) across `Food`, `Transportation`, `Entertainment`, `Utilities`, `Shopping`, `Health`, `Education`, and `Others`.

6. **PDF Reporting & Multi-Currency (`lib/services/pdf_service.dart`, `lib/utilities/export_helper.dart`, `lib/utilities/currency_formatter.dart`)**
   - `ExportHelper` filters transactions by `ReportRange` (`today`, `thisWeek`, `thisMonth`, `allTime`) and invokes `PdfService.exportTransactionReport` (`pdf` + `printing` packages with Poppins Google Fonts) to share or save/print a formatted A4 financial statement.
   - `CurrencyFormatter` supports 12 currencies (`INR` default, `USD`, `EUR`, `GBP`, `JPY`, `AED`, `AUD`, `CAD`, `SGD`, `CHF`, `CNY`, `SAR`).

---

## 2. Data Models

### `Transaction` (`lib/models/transaction.dart`, `@HiveType(typeId: 0)`)
| Field | Type | Description |
| --- | --- | --- |
| `id` | `String` | UUID identifier (also Firestore document ID) |
| `title` | `String` | Merchant or transaction description |
| `amount` | `double` | Transaction amount |
| `date` | `DateTime` | Timestamp of transaction |
| `paymentType` | `PaymentType` | `upi`, `cash`, or `card` (`@HiveType(typeId: 1)`) |
| `categoryLabel` | `String` | Category key mapped via `categoryMap` |
| `type` | `TransactionType` | `expense` or `income` (`@HiveType(typeId: 2)`) |
| `deletedAt` | `DateTime?` | Optional soft-delete timestamp |

---

## 3. Sync & Account Lifecycle

```mermaid
flowchart TD
    Launch["App Launch (AuthWrapper)"] --> Clean["Clear Legacy Demo Sessions"]
    Clean --> Check{"Active Session or Silent Google Login?"}
    Check -- "No" --> Login["LoginScreen (Google or Guest)"]
    Check -- "Yes (Guest)" --> LoadHive["Load Hive 'transactions' & 'app_settings'"]
    Check -- "Yes (Firebase UID)" --> MatchUID{"cached_uid == user.uid?"}
    MatchUID -- "Yes" --> StreamFS["Load Hive Cache + Watch Firestore Snapshot"]
    MatchUID -- "No" --> MigrateOrClear["Migrate Guest Txns or Reset Cache -> Watch Firestore"]
    Login --> Nav["MainNavigationScreen"]
    LoadHive --> Nav
    StreamFS --> Nav
    MigrateOrClear --> Nav
```

---

## 4. Visual Design System (`lib/utilities/app_colors.dart` & `lib/utilities/app_theme.dart`)

- **Obsidian OLED Canvas**: `#131313` background with layered dark surfaces (`#0E0E0E` to `#393939`).
- **Quantum Teal Accents**: Primary `#4FDBC8` / `#14B8A6` for positive balances, income, and primary CTAs; Secondary `#44E2CD`.
- **Coral Outflow**: `#FFB2B9` / `#FF7A8C` for expenses and overspend alerts.
- **Typography**: `Outfit` for display figures and headings, `Inter` for body and tabular metadata (`google_fonts`).
- **Reference Mockups**: Stitch HTML & PNG design references are stored in `stitch_designs/`.
