# Folio — Book Reader & Tracker

A cross-platform **Flutter** reading tracker built with an editorial paper aesthetic, format-aware progress tracking, mood/trope discovery, quotes & private notes, reading insights, Year-in-Review ("Wrapped"), and lightweight social + buddy reads.

## Features

- **Universal Library & Shelves**
  - Status shelves: *Reading*, *Want to Read (TBR)*, *Finished*, *DNF*
  - Format-aware progress tracking for:
    - **Physical books** (pages + barcode/ISBN scanner lookup)
    - **E-books** (EPUB/PDF percentage & page tracking)
    - **Audiobooks** (hours/minutes listened + playback speed adjustment for time-left estimates)
    - **Comics, manga & web novels** (chapters/volumes)
- **Smart Discovery & Content Safety**
  - Swappable `BookMetadataService` interface (`lib/services/book_api_service.dart`) backed by the free, no-key **Open Library API**, with graceful offline fallback to the local catalog
  - Filter by mood, trope, pace, length, format, and **exclude content warnings**
  - Personalized "Recommended For You" carousel
- **Reader Tools & Insights**
  - Quotes, highlights, and private notes **Journal** with shareable themed quote cards
  - Annual reading goal, 70-day streak heatmap, monthly pages chart, format breakdown donut, mood & genre charts
  - Swipeable **2026 Folio Wrapped** Year-in-Review cards
- **Lightweight Social & Buddy Reads**
  - Half-star ratings, written reviews with spoiler blur toggles
  - Friend activity feed with likes & spoiler protection
  - Buddy Reads group threads with milestone-locked spoiler messages

## Download on Android

Open the **Releases** page of this repository on your Android phone, download `app-release.apk`, and tap to install (allow "Install unknown apps" if prompted).

## Local Development

Built with Flutter `3.50.0` / Dart `3.14.0`:

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```
