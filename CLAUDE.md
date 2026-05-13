# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

ScentBox is a "Letterboxd for Perfumes" Flutter mobile app (iOS + Android). Users discover, log, rate, and review fragrances. Backend is Supabase (PostgreSQL + Auth + Storage + Realtime). UI language is Turkish.

## Commands

All commands run from the `scentbox/` subdirectory:

```bash
flutter pub get              # Install/sync dependencies
flutter analyze              # Lint (flutter_lints + riverpod_lint + custom_lint)
flutter test                 # Run all tests
flutter test test/widget_test.dart  # Run a single test file
flutter run                  # Run on connected device/emulator
flutter build apk            # Android APK
flutter build ios            # iOS build
```

## Architecture

### State Management: Riverpod (Manual)
- Uses `flutter_riverpod` with **manual** provider definitions (no code generation despite `riverpod_generator` being in dev_dependencies)
- Provider types used:
  - `Provider<T>` — repository instances and derived state
  - `FutureProvider<T>` / `FutureProvider.family<T, P>` — async data reads
  - `StateProvider<T>` — simple reactive state (search query, filters)
  - `StateNotifierProvider<N, S>` — complex mutable state with methods (auth, follow actions)
  - `StreamProvider<T>` — real-time auth state via `onAuthStateChange`
- Providers watch repositories and other providers for dependency chaining
- Async results rendered with `.when(data:, loading:, error:)` pattern

### Navigation: GoRouter
- Configured in `lib/core/router/app_router.dart`
- `ShellRoute` wraps bottom navigation with 4 tabs (Home, Search, Activity, Profile) plus a center Log button
- Auth-driven redirect: `GoRouter.redirect` checks auth state; Log button redirects to `/sign-in` if unauthenticated
- Router refreshes on auth state changes via `_AuthChangeNotifier` bridge
- Dynamic routes use slugs: `/perfume/:slug`, `/brand/:slug`, `/profile/:username`
- Auth screens (`/welcome`, `/sign-in`, `/sign-up`) live outside the ShellRoute

### Services
- `SupabaseService` — abstract final class with static methods; initialized in `main()` before `runApp()`
- `AuthService` — wraps Supabase auth (email + Google OAuth)
- `StorageService` — abstract final class with static methods for file uploads/deletions
- Initialization flow: `main()` → `WidgetsFlutterBinding.ensureInitialized()` → `SupabaseService.initialize()` → `ProviderScope` → `ScentboxApp`

### Feature Structure
Each feature in `lib/features/<feature>/` contains `screens/`, `providers/`, and `widgets/` subdirectories. Shared cross-feature code lives in `lib/shared/` (models, repositories, reusable widgets).

Features: `auth`, `home`, `search`, `perfume_detail`, `log`, `activity`, `profile`.

### Data Layer
- Repositories use `SupabaseService.client` directly with PostgREST query chaining
- Select fields defined as string constants in repositories to minimize bandwidth (e.g., `_perfumeDetailSelect`)
- Models use manual `fromJson` factory constructors (no freezed/equatable)
- Enums use extensions for Turkish labels and string parsing (e.g., `LogStatusExt`, `PerfumeGenderExt`)
- `LogStatus` enum (owned/tried/sampled/wishlist) drives status-related UI throughout the app
- Ratings: 0.5–5.0 in 0.5 increments (`AppConstants.ratingMin/Max/Step`)

### Design System
- Colors: `lib/core/constants/app_colors.dart` — primary navy `#1A1A2E`, secondary coral `#E94560`, accent gold `#F5C518`; status colors green (owned), blue (tried), purple (sampled), pink (wishlist)
- Theme: Material 3 with light + dark variants in `lib/core/theme/app_theme.dart`
- Loading states use `shimmer` package; images use `cached_network_image`

## Key Configuration

Before running, set in `lib/core/constants/app_constants.dart`:
- `supabaseUrl` — Supabase project URL
- `supabaseAnonKey` — Supabase anon key

Google Sign-In client IDs are placeholders in `lib/core/services/auth_service.dart`.

## Database Schema

Key tables: `brands`, `perfumes`, `notes`, `accords`, `perfume_notes`, `perfume_accords`, `profiles`, `logs`, `reviews`, `lists`, `follows`, `activities`. Stats (`log_count`, `avg_rating`, etc.) are denormalized and updated via database triggers. RLS policies enforce access control.
