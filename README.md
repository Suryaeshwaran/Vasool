# Vasool

A simple money-lending tracker for Android phones and tablets, built with Flutter and Firebase. The UI labels are in Tamil.

It keeps track of each person who has taken a loan, their daily payments, and what is still pending.

## Main Modules

📅 Daily-DL | 📆 Monthly | 📊 Reports | 💰 Outstanding Amounts | 📄 Statement | 📈 Profits

## Features

- Add, edit and delete a person (debtor) with loan amount, start date, end date and a note
- Date-wise payment table for each person, with Sundays highlighted
- Running balance calculated after every payment
- Details shown for each loan: total amount, three-month interest, brokerage, amount received and pending amount
- List screen with search by name or ID
- Filter by Pending, Paid or All, and sort by ID, name or highest due
- Paging of 50 records at a time with `<` `>` buttons
- Phone and tablet layouts: full-screen details on phones, list and details side by side on tablets
- Data stored in Cloud Firestore, with live updates

## Offline Support

Vasool supports offline functionality, allowing users to access and manage previously loaded data without an internet connection.

### What Works Offline

- **DL List:** View the last viewed DL list.
- **DL Details:** View and edit person details.
- **DL Details:** Updating income.
- **Monthly List:** View the last viewed Monthly list.
- **Monthly Details:** View, edit, and update `finalAmount`.
- **Monthly Details:** Updating `monthlyInterest`.
- **Reports:** View DL and Monthly reports.
- **Outstanding Amounts:** View data from cached memory.
- **Statement:** View data from cached memory.
- **Show Profits:** View data from cached memory.

### What Requires an Internet Connection

- **Add New Debtor:** Add new debtors in both DL and Monthly.
- **View / Reset Counter:** Requires an active internet connection.
  
## Tech stack

- Flutter (Dart)
- Firebase / Cloud Firestore
- `intl` for date and number formatting

## Project structure

```
lib/
  calc.dart          # balance calculations
  strings.dart       # Tamil UI labels
  data/repo.dart     # Firestore access
  models/debtor.dart # Debtor model
  screens/           # list, details, add/edit and other screens
```

## Getting started

1. Install [Flutter](https://docs.flutter.dev/get-started/install).
2. Clone the repository and fetch packages:
   ```bash
   git clone <your-repo-url>
   cd vasool
   flutter pub get
   ```
3. Add your Firebase config:
   - Create a Firebase project and enable Cloud Firestore.
   - Add an Android app and place `google-services.json` in `android/app/`.
4. Run the app:
   ```bash
   flutter run
   ```

## Build

```bash
flutter build apk --release
```

## Notes

- Built for personal use by a single user.
- Payments are entered per day by tapping the credit cell in the details table.

## Poster

![alt text](images/Vasool_App_Poster.png)

![alt text](images/vasool_poster.png)
