# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

**Vasool** is a Flutter-based financial tracking application for managing daily and monthly loans/debts. The app uses Firebase for authentication (Google Sign-In) and Firestore for data persistence. The UI displays financial information in Tamil and English.

## Tech Stack

- **Framework**: Flutter (Dart 3.13.5+)
- **Backend**: Firebase (Authentication + Firestore)
- **Key Dependencies**:
  - `firebase_core`, `firebase_auth`, `cloud_firestore` — Firebase integration
  - `google_sign_in` — Native Google authentication
  - `intl` — Internationalization for date/number formatting

## Project Structure

```
lib/
├── main.dart              # App entry point, Firebase init, AuthGate
├── calc.dart              # Financial calculation utilities (totalDue, balance, etc.)
├── strings.dart           # S class with centralized string constants (Tamil + English)
├── firebase_options.dart  # Firebase configuration (auto-generated)
├── models/
│   ├── debtor.dart        # Debtor model (serialization from Firestore)
│   └── monthly_loan.dart  # Monthly loan model
├── data/
│   ├── repo.dart          # Singleton Repo class: Firebase auth, Firestore queries
│   └── monthly_repo.dart  # Repository for monthly loan operations
└── screens/               # UI screens (~13 screens for different views)
    ├── login_screen.dart
    ├── home_screen.dart
    ├── list_screen.dart, details_screen.dart
    ├── add_screen.dart, add_monthly_screen.dart
    ├── monthly_list_screen.dart, monthly_details_screen.dart
    ├── reports_screen.dart, monthly_reports_screen.dart
    ├── statement_screen.dart
    ├── pending_dl_screen.dart
    └── reset_counter_screen.dart
```

## Architecture & Key Design Patterns

### Data Access Layer
- **Repo** (singleton `Repo.i`) — centralized Firebase Firestore operations; manages auth state via `Stream<User?> authChanges`
- **MonthlyRepo** — separate repository for monthly loan operations
- **Models** — `Debtor` and `MonthlyLoan` with `toMap()`/`fromMap()` for Firestore serialization

### Localization
- **strings.dart** (`S` class) — all UI strings (Tamil & English) are defined as constants here
- Recent activity shows migration of inline Tamil strings to centralized `S` constants (see commits like `ccdb3a0`)
- Usage: `S.appName`, `S.totalAmount`, `S.monthlyInterest`, etc.

### UI Patterns
- Heavy use of **responsive tables** with sticky headers and lazy-loaded bordered rows (List screen family)
- Tablet support: dynamic left pane width (e.g., 480px on tablet)
- Material Design 3 with green color scheme (`#0F6E13`)
- Screens typically fetch data from Repo and rebuild on changes

### Authentication
- Google Sign-In via `Repo.signInWithGoogle()` (native account picker on each platform)
- Only two allowed emails hardcoded in `Repo.allowedEmails` and enforced in Firestore rules
- `AuthGate` widget shows LoginScreen until an allowed account signs in

## Development Workflow

### Prerequisites
- Flutter SDK (3.13.5 or later)
- Android/iOS development environment set up
- Firebase project configured with Google services

### Common Commands

#### Build & Run
```bash
# Run app in debug mode (default target is physical device or emulator)
flutter run

# Run on a specific device
flutter run -d <device_id>

# Build release APK
flutter build apk --release

# Build iOS app
flutter build ios --release
```

#### Code Quality
```bash
# Analyze code for issues (uses analysis_options.yaml)
flutter analyze

# Format code (uses Dart formatter)
dart format lib/

# Run linter
dart run_tests
```

#### Testing
```bash
# Run all tests
flutter test

# Run widget test only
flutter test test/widget_test.dart
```

#### Dependencies
```bash
# Get/update dependencies
flutter pub get

# Upgrade all dependencies (including major versions)
flutter pub upgrade --major-versions

# Check for outdated packages
flutter pub outdated
```

### Firebase Setup
- Firebase is initialized in `main.dart` using auto-generated `firebase_options.dart`
- Android uses `android/app/google-services.json`
- Ensure Firebase project is properly configured for both Android and iOS platforms

## Important Notes

### Allowed Users
Two Google accounts are currently allowed:
- `suryaeshwaran@gmail.com`
- `senthilvanthan@gmail.com`

To add a new allowed user:
1. Add email to `Repo.allowedEmails` in `lib/data/repo.dart`
2. Update Firestore security rules to include the new email

### Financial Calculations
Core calculations are in `calc.dart`. The app calculates:
- **Total Due** — principal with added interest/brokerage
- **Balance** — total due minus amount received
- Some operations filter out accounts with balance = 0 (see recent commit `9d3374d`)

### Model Serialization
Both `Debtor` and `MonthlyLoan` use:
- `toMap()` for Firestore write operations
- `fromMap()` factory constructor for Firestore read operations
- Handles nullable fields (e.g., `note` field added retroactively)

### String Localization Pattern
When adding UI text:
1. Add the string constant to `strings.dart` in the `S` class
2. Use `S.<constantName>` throughout screens
3. Recent commits show this pattern being consistently applied

## Common Development Tasks

### Adding a New Screen
1. Create `lib/screens/my_new_screen.dart` with a StatelessWidget or StatefulWidget
2. Import necessary models, strings, and repo
3. Use `Repo.i` for data access
4. Navigate from existing screens using `Navigator.push()` or similar
5. Test on both phone and tablet layouts (use `MediaQuery` for responsive sizing)

### Modifying Financial Calculations
1. Update logic in `calc.dart`
2. Test impact on Debtor/MonthlyLoan balance calculations
3. Verify UI screens that display calculated values update correctly

### Adding a New String Constant
1. Add the constant to `S` class in `strings.dart` with both Tamil and English translations
2. Use throughout screens
3. Keep translation quality consistent with existing patterns

## Testing
- Widget test template exists in `test/widget_test.dart`
- Tests are currently minimal; expand as features grow
- Run with: `flutter test`

## Git Workflow
- Recent commits show clear, descriptive messages focused on UI/feature changes
- Common patterns: "Add [feature]", "Remove [feature]", "Fix [issue]", "Migrate [pattern]"
