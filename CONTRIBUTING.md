# Contributing to Expense Trace

Thank you for your interest in contributing to **Expense Trace**!

## Development Setup

### Prerequisites
- **Flutter 3.44+ / Dart 3.6+** (`3.12+` recommended)
- **Android SDK / `adb`** (optional, for device debugging and APK builds)
- **Xcode / CocoaPods** (optional, for iOS builds on macOS)

### Running Checks Locally

1. **Install dependencies:**
   ```bash
   flutter pub get
   ```

2. **Regenerate Hive adapters (if modifying `@HiveType` models):**
   ```bash
   dart run build_runner build --delete-conflicting-outputs
   ```

3. **Run static analysis & unit/widget tests:**
   ```bash
   flutter analyze
   flutter test
   ```

## Pull Request Guidelines
- Ensure `flutter analyze` reports zero issues and `flutter test` passes completely before opening a PR.
- Keep user data strictly isolated: never introduce hardcoded demo budgets, fake transactions, or simulated stats in production UI paths.
- Never commit keystore files, `.env` files, `android/local.properties`, or ad-hoc debug binaries (only official release builds belong in `releases/ExpenseTrace.apk`).
- Add unit or widget tests in `test/widget_test.dart` for new models, services, formatters, or UI flows.
