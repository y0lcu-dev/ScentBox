# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

ScentBox is a "Letterboxd for Perfumes" Flutter mobile app (iOS + Android). Users discover, log, rate, and review fragrances. Backend is Supabase (PostgreSQL + Auth + Storage + Realtime). UI language is Turkish.

## Commands

All commands run from the `scentbox/` subdirectory:

```bash
flutter pub get              # Install/sync dependencies
flutter pub run build_runner build --delete-conflicting-outputs  # Generate Riverpod code
flutter analyze              # Lint (flutter_lints + riverpod_lint + custom_lint)
flutter test                 # Run all tests
flutter test test/widget_test.dart  # Run a single test file
flutter run                  # Run on connected device/emulator
flutter build apk            # Android APK
flutter build appbundle      # Android App Bundle
flutter build ios            # iOS build
```

## Architecture

### State Management: Riverpod
- Uses `flutter_riverpod` with code generation (`riverpod_annotation`, `riverpod_generator`)
- Pattern: `FutureProvider` for async data reads, `StateNotifierProvider` for mutable state
- Run `build_runner` after adding/changing `@riverpod` annotated code

### Navigation: GoRouter
- Configured in `lib/core/router/app_router.dart`
- `ShellRoute` wraps the 5-tab bottom navigation (Home, Search, Activity, Profile + Log button)
- Log button checks `isAuthenticatedProvider` and redirects to `/sign-in` if unauthenticated
- Dynamic routes use slugs: `/perfume/:slug`, `/brand/:slug`

### Backend: Supabase
- Client singleton in `lib/core/services/supabase_service.dart`
- Auth wrapper in `lib/core/services/auth_service.dart` (email + Google OAuth)
- Credentials are placeholders in `lib/core/constants/app_constants.dart` — must be set before running

### Feature Structure
Each feature in `lib/features/<feature>/` contains `screens/`, `providers/`, and `widgets/` subdirectories. Shared cross-feature code lives in `lib/shared/` (models, repositories, reusable widgets).

### Data Layer
- Repositories in `lib/shared/repositories/` use `SupabaseService.client` directly
- Models in `lib/shared/models/` use `fromJson` factory constructors for Supabase response parsing
- `LogStatus` enum (owned/tried/sampled/wishlist) drives status-related UI throughout the app

### Design System
- Colors: `lib/core/constants/app_colors.dart` — primary navy `#1A1A2E`, secondary coral `#E94560`, accent gold `#F5C518`
- Typography: `lib/core/constants/app_text_styles.dart`
- Theme: Material 3 with light + dark variants in `lib/core/theme/app_theme.dart`

## Key Configuration

Before running, set in `lib/core/constants/app_constants.dart`:
- `supabaseUrl` — Supabase project URL
- `supabaseAnonKey` — Supabase anon key

Google Sign-In client IDs are placeholders in `lib/core/services/auth_service.dart`.

## Database Schema

Defined in `scentbox_prd.md`. Key tables: `brands`, `perfumes`, `notes`, `accords`, `perfume_notes`, `perfume_accords`, `profiles`, `logs`, `reviews`, `lists`, `follows`, `activities`. Stats (`log_count`, `avg_rating`, etc.) are denormalized and updated via database triggers. RLS policies enforce access control.
