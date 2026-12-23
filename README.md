<div align="center">

<img src="assets/images/icon.png" alt="Expense Trace logo" width="88" />

# Expense Trace

**A sleek, offline-first personal finance & receipt-scanning expense tracker built with Flutter, Hive, Firebase, and On-Device ML Kit OCR.**

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.44%2B-02569B?logo=flutter&logoColor=white)](pubspec.yaml)
[![Dart](https://img.shields.io/badge/Dart-3.6%2B-0175C2?logo=dart&logoColor=white)](pubspec.yaml)
[![Firebase](https://img.shields.io/badge/Firebase-Auth_%26_Firestore-FFCA28?logo=firebase&logoColor=black)](lib/services/firestore_service.dart)
[![CI](https://github.com/kural-flutterdev/Expense-tracker/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/kural-flutterdev/Expense-tracker/actions/workflows/ci.yml)

<br/>

[![Download Android APK](https://img.shields.io/badge/Download_APK-Latest_Android_Release-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://github.com/kural-flutterdev/Expense-tracker/raw/main/releases/ExpenseTrace.apk)

<sub>On your phone? Tap the button above (or [`releases/ExpenseTrace.apk`](releases/ExpenseTrace.apk)) to download the Android APK directly.</sub>

[Features](#features) · [Architecture](#architecture) · [UI Showcase](#ui-showcase) · [Quick Start](#quick-start) · [Security & Privacy](#security--privacy) · [Development & Tests](#development--tests)

</div>

---

## Overview

**Expense Trace** combines an Obsidian OLED visual aesthetic with fast, privacy-respecting expense tracking. Log income and expenses in seconds, scan physical or digital receipts directly on-device with Google ML Kit, monitor monthly budgets and spending trends, and export certified A4 PDF statements—all working offline via **Hive** with optional real-time **Cloud Firestore** sync when signed in with Google.

---

## Features

- **Obsidian OLED Dashboard (`HomeScreen`)**:
  - Real-time **Net Balance** hero card with animated counter (`TransactionFlipper`), total income vs. expense summary, and quick-action pills (Add Income, Add Expense, Scan Receipt, Analytics, Export PDF).
  - **Monthly Budget Tracker** with live utilization progress bar and threshold warnings.
  - Animated orbital **Splash Screen** (`SplashScreen`) and glassmorphic floating pill bottom navigation bar (`MainNavigationScreen`).
- **On-Device AI Receipt Scanner (`ReceiptScannerScreen` & `OcrService`)**:
  - Capture receipts via camera or pick from gallery using **Google ML Kit Text Recognition**—100% on-device with zero external API keys.
  - Heuristic amount scoring (`_AmountCandidate`) prioritizing currency-tagged totals and font height while filtering out account/reference numbers.
  - Automatic merchant, date, and category inference (`Food`, `Transportation`, `Entertainment`, `Utilities`, `Shopping`, `Health`, `Education`, `Others`) with a toggleable AI auto-categorization setting.
- **Spending Analytics (`StatsScreen`)**:
  - Switch between **This Month**, **Last Month**, **Yearly**, and **All Time** windows.
  - Interactive bar charts (`fl_chart`), category spend breakdown percentages, and income vs. expense comparisons.
- **Activity Ledger (`ExpenseScreen`)**:
  - Instant keyword search across titles, categories, and amounts.
  - Filter by transaction type (`All`, `Expenses`, `Income`) and timeframe (`All`, `Weekly`, `Monthly`), grouped chronologically (`Today`, `Yesterday`, date headers) with safe-delete confirmation (`SafeDeleteDialog`).
- **Hybrid Offline-First & Cloud Sync (`HiveService` + `FirestoreService` + `AuthService`)**:
  - **Guest Mode**: Local-only persistence via Hive (`transactions`, `auth_box`, `app_settings`) with zero dummy seed data.
  - **Google Sign-In + Firebase Auth**: Real-time `users/{uid}/transactions` Firestore sync, automatic local-to-cloud migration on first sign-in, and strict UID cache isolation on account switch or sign-out.
- **Governance, Multi-Currency, PDF Export & Developer Diagnostics (`ProfileScreen`)**:
  - Circular **Spend vs. Income Health Gauge** showing remaining budget or overspend status.
  - **12 Supported Currencies** (`CurrencyFormatter`): `INR` (default), `USD`, `EUR`, `GBP`, `JPY`, `AED`, `AUD`, `CAD`, `SGD`, `CHF`, `CNY`, `SAR`.
  - **PDF Statement Generator (`PdfService` + `ExportHelper`)**: Export or share A4 PDF reports with summary cards, category breakdowns, and transaction tables for `Today`, `This Week`, `This Month`, or `All Time`.
  - Hidden **7-Tap Developer Diagnostics** sheet on the version footer for inspecting sync state, local Hive cache counts, forcing reload, clearing local cache, or wiping transactions.

---

## Architecture

```mermaid
flowchart LR
    UI["Flutter UI<br/>(Home · Stats · Activity · Scanner · Profile)"]
    Provider["State Layer<br/>TransactionProvider & ThemeProvider"]

    subgraph Local["On-Device Engine"]
        Hive["Hive Local Storage<br/>transactions · auth_box · app_settings"]
        MLKit["Google ML Kit OCR<br/>OcrService"]
        PDF["PDF & Printing<br/>PdfService & ExportHelper"]
    end

    subgraph Cloud["Optional Cloud Sync"]
        Auth["Firebase Auth<br/>& Google Sign-In"]
        Firestore["Cloud Firestore<br/>users/{uid}/transactions"]
    end

    UI <--> Provider
    Provider <-->|"Instant local read/write"| Hive
    UI -->|"Camera / Gallery scan"| MLKit
    UI -->|"A4 statement export"| PDF
    Provider <-->|"Real-time snapshots (when signed in)"| Firestore
    Auth -->|"UID session & isolation"| Provider
```

> See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the full module breakdown, Hive/Firestore sync lifecycle, and data model reference.

---

## UI Showcase

<div align="center">
<table>
  <tr>
    <td align="center"><b>Splash</b></td>
    <td align="center"><b>Welcome & Login</b></td>
    <td align="center"><b>Home Dashboard</b></td>
    <td align="center"><b>Add Transaction</b></td>
  </tr>
  <tr>
    <td><img src="stitch_designs/Animated_Splash_Screen_0093384fb53e4cc5bdb764f67218815c.png" alt="Splash Screen" width="180"/></td>
    <td><img src="stitch_designs/Welcome_and_Login_7bdb237a23f345e4a5ba76c074f9eed6.png" alt="Welcome and Login" width="180"/></td>
    <td><img src="stitch_designs/Home_Dashboard_63b9d3c4932e4237b74879d6d3900de3.png" alt="Home Dashboard" width="180"/></td>
    <td><img src="stitch_designs/Add_Transaction_eeef75690a6a4338ae547efd36e9b649.png" alt="Add Transaction" width="180"/></td>
  </tr>
  <tr>
    <td align="center"><b>Receipt Scanner</b></td>
    <td align="center"><b>Activity Ledger</b></td>
    <td align="center"><b>Spending Analytics</b></td>
    <td align="center"><b>Profile & Health</b></td>
  </tr>
  <tr>
    <td><img src="stitch_designs/Receipt_Scanner_97c50caab57144faa207a48c9d0815c6.png" alt="Receipt Scanner" width="180"/></td>
    <td><img src="stitch_designs/Activity_Ledger_5f1b0273c9fe4c6498248cccb50489e6.png" alt="Activity Ledger" width="180"/></td>
    <td><img src="stitch_designs/Spending_Analytics_19dd2c4063ed4ce4b9d6413540db8e56.png" alt="Spending Analytics" width="180"/></td>
    <td><img src="stitch_designs/Profile_and_Financial_Health_7355b20d1ead462e835bcb1ae8ea3e97.png" alt="Profile and Financial Health" width="180"/></td>
  </tr>
</table>
</div>

---

## Quick Start

### 1. Prerequisites

| Component | Version | Purpose |
| --- | --- | --- |
| [Flutter](https://flutter.dev/) | `3.44+` | Building and running the Flutter client (Dart `3.6+` / `3.12+`) |
| [Android SDK / `adb`](https://developer.android.com/tools/releases/platform-tools) | Latest | Running on Android devices or building release APKs |
| [Firebase](https://firebase.google.com/) | Configured | Optional: Google Sign-In & Cloud Firestore sync (Guest Mode works offline without setup) |

### 2. Install on Android (Fastest)

1. Tap **[Download Android APK](https://github.com/kural-flutterdev/Expense-tracker/raw/main/releases/ExpenseTrace.apk)** (or install [`releases/ExpenseTrace.apk`](releases/ExpenseTrace.apk)).
2. Open the downloaded `.apk` on your Android device and allow **Install unknown apps** if prompted.

### 3. Clone & Run from Source

```bash
git clone https://github.com/kural-flutterdev/Expense-tracker.git
cd Expense-tracker

flutter pub get
flutter run
```

### 4. Build Release APK

```bash
flutter pub get
flutter build apk --release
```

On Windows, you can run `scripts\build-apk.bat` to build the release APK and update `releases\ExpenseTrace.apk` automatically:

```bat
scripts\build-apk.bat
adb install -r releases\ExpenseTrace.apk
```

---

## Project Structure

```text
Expense-tracker/
├── .github/workflows/ci.yml    # GitHub Actions CI (flutter analyze + flutter test)
├── assets/                     # App logo, splash artwork, and icons
├── docs/ARCHITECTURE.md        # Module, sync lifecycle & data model reference
├── lib/
│   ├── main.dart               # App bootstrap, Hive/Firebase init & AuthWrapper
│   ├── models/                 # Transaction, PaymentType, TransactionType, Categories & ReportRange
│   ├── services/               # AuthService, FirestoreService, HiveService, OcrService, PdfService
│   ├── utilities/              # TransactionProvider, ThemeProvider, AppTheme, AppColor, CurrencyFormatter, ExportHelper
│   ├── view/                   # Splash, Login, Navigation, Home, Stats, Activity, Add, Scanner & Profile screens
│   └── widgets/                # TransactionFlipper, SafeDeleteDialog, UserAvatar, Charts & Inputs
├── releases/                   # Prebuilt Android release APK for direct download
│   └── ExpenseTrace.apk
├── scripts/                    # Helper scripts (build-apk.bat)
├── stitch_designs/             # UI reference screens & design manifest
├── test/widget_test.dart       # Unit & widget test suite
├── CONTRIBUTING.md
├── SECURITY.md
├── LICENSE                     # MIT License
└── pubspec.yaml
```

---

## Security & Privacy

- **Local-First Guest Mode**: All transactions and settings remain strictly on-device in Hive boxes when using Guest Mode.
- **Per-User Cloud Isolation**: Signed-in users store records under `users/{uid}/transactions`, and signing out clears cached local transactions and `cached_uid`.
- **On-Device OCR**: Receipt parsing runs locally with Google ML Kit without transmitting receipt images to third-party APIs.

See [SECURITY.md](SECURITY.md) for the full privacy and security model.

---

## Development & Tests

```bash
# 1. Fetch dependencies
flutter pub get

# 2. Run static analysis
flutter analyze

# 3. Run unit & widget tests
flutter test

# 4. Regenerate Hive type adapters (after editing @HiveType models)
dart run build_runner build --delete-conflicting-outputs
```

---

## License

Released under the [MIT License](LICENSE).
