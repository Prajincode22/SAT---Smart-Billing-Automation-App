# SAT Billing App (`sat_bill_app`)

A cross-platform billing and invoicing application built with **Flutter** for **SAT Traders**. Designed to streamline daily billing workflows, manage product records, calculate taxes accurately, and export professional invoices.

---

## ✨ Features

* **Invoice Generation:** Quickly create, review, and manage customer invoices.
* **Automated Tax Calculations:** Built-in tax computation to minimize manual errors during billing.
* **Product Record Management:** Easily maintain and reference product catalogs, including records sourced from past sales files.
* **Document Exports:** Export and share formatted invoices for printing or digital record-keeping.
* **Cross-Platform Support:** Runs natively across desktop and mobile environments.

---

## 🛠️ Tech Stack

* **Framework:** [Flutter](https://flutter.dev/)
* **Language:** [Dart](https://dart.dev/)
* **CI/CD:** GitHub Actions (automated macOS & iOS builds)

---

## 🚀 Getting Started

### Prerequisites

Make sure you have the following installed on your development machine:
* [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel recommended)
* [Git](https://git-scm.com/)
* **For macOS / iOS builds:** Xcode and CocoaPods
* **For Android builds:** Android Studio / Android SDK

### Local Setup

1. **Clone the repository:**
   ```bash
   git clone https://github.com/<your-username>/sat_bill_app.git
   cd sat_bill_app
   ```

2. **Install dependencies:**
   ```bash
   flutter pub get
   ```

3. **Run the app:**
   ```bash
   flutter run
   ```
   *(Specify a target device if needed, e.g., `flutter run -d macos` or `flutter run -d chrome`.)*

---

## 📦 Automated Builds (CI/CD)

This repository includes GitHub Actions workflows to automate platform builds:

* **macOS:** Builds the standalone `.app` bundle.
* **iOS:** Builds an unsigned `.ipa` package for sideloading or external signing.

To download the latest builds:
1. Go to the **Actions** tab in this GitHub repository.
2. Select the latest successful workflow run.
3. Download the generated build artifacts from the **Artifacts** section.

---

## 📁 Project Structure

```text
sat_bill_app/
├── .github/workflows/   # GitHub Actions CI/CD pipelines
├── lib/                 # Main Dart source code (UI, models, billing logic)
├── assets/              # Images, fonts, and static resources
├── macos/               # macOS platform configuration
├── ios/                 # iOS platform configuration
├── android/             # Android platform configuration
└── pubspec.yaml         # Project dependencies and metadata
```

---

## 📄 License

This project is proprietary software developed for **SAT Traders**. All rights reserved.
