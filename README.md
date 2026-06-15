# Couple Product

Couple Product is a Flutter app for a private shared space between two people.
It keeps the original product idea independent from any real couple data: plans,
memories, a shared whiteboard, music compatibility, wishlists, countdowns and a
map of saved places.

This repository is sanitized for portfolio/product development. It does not
include Firebase files, Supabase project links, signing keys, personal photos or
real user data.

## Demo Identity

Use only fictional data while developing this public version:

- Couple: Alex and Sam.
- Cities: Zaragoza and Berlin.
- Music users: `alex_music` and `sam_music`.
- Places: fictional venues or generic city labels.
- Dates: fictional future or historical demo dates.
- Photos: generic placeholders or user-provided local test images.

## Active Modules

- Home: overview, next meetup and feature navigation.
- Countdown: shared important dates.
- Calendar and album: plans, day memories, notes, photos and songs.
- Timeline: chronological view of saved moments.
- Story map: saved places from calendar events.
- Music: Last.fm recent tracks and weekly compatibility.
- Whiteboard: shared drawing canvas and Android widget.
- Wishlist: shared ideas for food, films/series and plans.

Live location sharing and experimental map previews are intentionally removed
from this version.

## Configuration

The app runs without real backend configuration and shows degraded states where
needed.

Use `--dart-define` values only with throwaway development projects:

```powershell
flutter run `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY `
  --dart-define=LASTFM_API_KEY=YOUR_LASTFM_API_KEY `
  --dart-define=SELF_LASTFM_USER=alex_music `
  --dart-define=PARTNER_LASTFM_USER=sam_music `
  --dart-define=GOOGLE_MAPS_API_KEY=YOUR_MAPS_KEY
```

Do not commit `.env`, Firebase config files, service accounts, signing keys or
real API keys.

## Android

- Package: `dev.coupleproduct.app`.
- Visible name: `Couple Product`.
- Firebase is not connected by default.
- Google Maps requires a development key passed at build/runtime.

## Development

```powershell
flutter pub get
flutter analyze
flutter test
```
