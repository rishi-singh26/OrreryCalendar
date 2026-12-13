<p align="center">
  <picture>
    <img src="docs/images/Primary.png" width="140" style="border-radius: 28px;" alt="Orrery app icon">
  </picture>
</p>

<h1 align="center">Orrery</h1>
<p align="center">A calm, on-device orrery for exploring where the planets and Moon stood on any day.</p>

---

<p align="center">
  <img src="docs/images/AppLook-2.png" alt="Orrery app screenshots" width="100%">
</p>

<p align="center">
  <img src="docs/images/AppLook.png" alt="Orrery app screenshots" width="100%">
</p>

<p align="center">
  <img src="docs/images/AppLook-1.png" alt="Orrery app screenshots" width="100%">
</p>

## About

Orrery draws the Sun, the eight planets, and the Moon's phase for any date you choose — past, present, or centuries into the future — entirely on your device. Scrub a timeline, jump to a date, and watch the solar system rearrange itself in real time.

All positions are computed locally with a vendored copy of [Astronomy Engine](https://github.com/cosinekitty/astronomy), so there's no network call, no server, and no tracking involved in showing you the sky.

Apart from iCloud sync of your saved dates, the only network request the app makes is an optional update check: it asks Apple's public App Store lookup service for the latest version of Orrery, sending just the app's bundle identifier. You can turn the automatic check off in Settings.

## Features

- **Live orrery chart** — the Sun and 8 planets plotted by true orbital distance and ecliptic longitude, redrawn as you move through time.
- **Planet detail** — tap into any planet for an interactive 3D model you can rotate and zoom, with an optional date that stays synced to the main timeline.
- **Moon phase discs** — Northern and Southern hemisphere views with illumination percentage, plus an optional Moon size control.
- **Scrub timeline** — drag, scroll, or use the trackpad/scroll wheel to glide through days, with month/year tick marks (adjustable boundary ticks), haptic feedback, and a graphical date picker for jumping straight to a date.
- **Auto Play** — let the date advance on its own, with adjustable speed (days, weeks, or months per second), direction, and control over what happens when you change the date manually.
- **Save & share** — bookmark interesting dates, sync them across your devices via iCloud, and share them as a polaroid-style card.
- **Customizable display** — toggle orbit rings, planet labels, the Sun halo, and the Moon size control; switch between system, light, and dark appearance.
- **Alternate app icons** — pick from several icon styles (iOS / iPadOS).
- **Update notices** — a prompt with release notes when a newer version is on the App Store, plus a manual check in Settings.
- **Adjustable date range** — cache anywhere from ±5 to ±100 years of positions, computed once and stored locally, and extend the range on demand.
- **Adaptive SwiftUI app** — one codebase with layouts tuned for iPhone, iPad, and Mac.

## Built with

- **SwiftUI** for the interface, with layouts that adapt between compact and large screens.
- **SwiftData** for persisting cached planetary data and saved dates.
- **[Astronomy Engine](https://github.com/cosinekitty/astronomy)** (vendored, MIT licensed) for on-device astronomical calculations — see [`NOTICES.md`](NOTICES.md) for details.

## Web app

A browser version for tablets and computers (768px and wider), with a landing page, lives in [`web/`](web/). It's written in TypeScript and built with [Vite](https://vite.dev) and hosted on GitHub Pages.

```bash
cd web
npm install
npm run dev      # local development
npm test         # unit tests
npm run build    # type-check, then write the site to web/dist
```

[The workflow](.github/workflows/web.yml) tests, builds and deploys the site when a change to `web/` reaches `main`; it can also be run by hand from the Actions tab. Pull requests labelled `web-app` are tested and built without deploying. Build output isn't committed. Once, in the repository's settings, set **Pages → Source** to **GitHub Actions** and **Pages → Custom domain** to `orrery.rishisingh.in`, and point that domain's DNS at GitHub Pages.

The site includes the [privacy policy](web/privacy-policy.html) and [terms of service](web/terms-of-service.html) for both the web app and the Swift app, which links to them at that domain. Update them, and their effective dates, whenever either app starts handling data differently.

It computes positions with the same release of Astronomy Engine as the app (its JavaScript package). Settings and saved dates are kept in the browser and don't sync with the app.

## Requirements

- Xcode 26 or later
- iOS / iPadOS 18.6+ or macOS 15.6+

## Getting started

```bash
git clone https://github.com/rishi-singh26/OrreryCalendar-SwiftUI.git
cd OrreryCalendar-SwiftUI
open Orrery.xcodeproj
```

Select the `Orrery` scheme and run it on your simulator or device of choice.

## Project structure

```
Orrery/
├── App/                # App entry point and app storage keys
├── Core/               # Non-UI logic: astronomy bridge and persistence
├── Features/           # Screens and feature-specific views and logic
├── DesignSystem/       # Theme, reusable controls, shapes, and extensions
├── InAppNotification/  # In-app notifications: an overlay on iOS, a window each on macOS
└── Resources/          # Asset catalog, app icons, and 3D models
AstronomyEngine/        # Vendored Astronomy Engine (Swift package wrapping the C library)
web/                    # Web app and landing page source (TypeScript, Vite)
docs/images/            # README images
```

## Acknowledgments

Planetary and lunar positions are computed using [Astronomy Engine](https://github.com/cosinekitty/astronomy) by Don Cross. See [`NOTICES.md`](NOTICES.md) for the full third-party notice.

## License

Orrery is released under the [MIT License](LICENSE). Third-party components retain their own licenses — see [`NOTICES.md`](NOTICES.md).
