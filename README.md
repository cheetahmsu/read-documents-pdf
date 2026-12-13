# Doc Scanner

A document scanner for **Android** and **iOS**, built with Flutter. Photograph a paper document; the app finds the edges, crops and flattens the page, whitens the paper, and exports a **PDF**. On-device text recognition (OCR) reads English and Vietnamese (with diacritics) and exports **Word (.docx)**, **Excel (.xlsx)** and plain text.

**Fully offline.** Everything runs on the device; the app never sends images or documents anywhere. The Android build doesn't even have the Internet permission (CI checks this on every build).

## Features

- **Scan with the camera** or **import photos**, many pages at once.
  - iPhone: Apple's VisionKit document camera, with automatic edge detection and capture.
  - Android: Google's ML Kit document scanner (through Google Play services), with edge detection and perspective correction. Devices without Google Play services fall back to a manual crop screen.
- **Per-page filters:** Original, Enhance (removes shadows, white paper, keeps colour), Gray, B&W.
- Rotate, delete, add and reorder pages; rename and search documents.
- **Text recognition** with ML Kit Text Recognition (Latin script, includes Vietnamese). The model is bundled in the app. View, edit and copy the recognized text.
- **Export** and share through the system share sheet (Files, email, chat apps…):
  - **PDF**, sized to the scan or on A4 pages. Once text is recognized, the PDF has an invisible text layer in the right place, so text can be searched, selected and copied.
  - **Word**: one Word page per scanned page, Times New Roman 13. Uses your edited text.
  - **Excel**: rebuilds tables from the text positions (rows by height, columns by gaps). One sheet per scanned page. Numbers such as `1,500.00`, `1.500.000` or `12,5` become number cells; phone numbers and codes with a leading zero stay text.
  - **Plain text (.txt)**.
- Follows the system light/dark mode.

### Limitations

- Handwriting is recognized poorly; clear print works well.
- Excel guesses the table from text positions, so complex tables with merged cells may shift columns. Check the result after exporting.
- A scanned page can't be re-cropped yet. Delete it and scan again.

## Code layout

```
lib/
  main.dart                      start-up, calls the system document scanner
  models/document.dart           Document, Page, Filter
  models/ocr.dart                Text recognition result (blocks, lines, words, positions)
  services/document_store.dart   stores documents and images in the app's private folder
  services/image_filters.dart    image filters (paper whitening, gray, B&W), rotation, downsizing
  services/ocr_service.dart      text recognition with ML Kit
  export/pdf_writer.dart         writes the PDF with an invisible text layer
  export/office_writer.dart      writes Word (.docx) and Excel (.xlsx)
  export/table_builder.dart      rebuilds tables from text positions, parses numbers
  state/app_state.dart           app state: scan, edit, export
  screens/                       Documents, Document, Page and Text screens
assets/fonts/NotoSans-Regular.ttf  font for the PDF text layer (SIL Open Font License)
```

Main packages: `cunning_document_scanner`, `google_mlkit_text_recognition`, `pdf`, `image`, `archive`, `share_plus`.

## Run locally

1. Install Flutter (stable): https://docs.flutter.dev/get-started/install
2. `flutter pub get`
3. `flutter test --exclude-tags screenshots`
4. `flutter run` (needs a real phone for the scanner and text recognition; the iOS simulator has no camera)

Regenerate the store screenshots: `flutter test test/screenshots_test.dart --update-goldens --tags screenshots`, then copy `test/screenshots/*.png` to `store/appstore/`.

## Build and publish

- Android: every push to `main` builds an `.apk` (for testing) and an `.aab` (for Google Play) under Actions → **Build**.
- iOS: see [APP_STORE.md](APP_STORE.md). The build runs on a GitHub Mac (Actions → **iOS to TestFlight**).
- Privacy declarations on both stores: **no data collected**.

Bundle ID / applicationId: `com.cheetahmsu.quettailieu`.

© 2026 cheetahmsu
