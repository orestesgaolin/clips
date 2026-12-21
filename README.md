# Clips

<div align="center">
  <img src="./docs/icon.png" width="250">
</div>

<!-- Download button -->
<div align="center">
  <a href="https://github.com/orestesgaolin/clips/releases/latest" target="_blank">
    Download latest release</br>
    <img src="https://img.shields.io/github/v/release/orestesgaolin/clips" alt="Download ">
  </a>
</div>

<div align="center">
  <a href="https://apps.apple.com/us/app/clips-clipboard-manager/id6772169904?mt=12&itscg=30200&itsct=apps_box_badge&mttnsubad=6772169904" style="display: inline-block;">
    <img src="https://toolbox.marketingtools.apple.com/api/v2/badges/download-on-the-app-store/black/en-us?releaseDate=1779753600" alt="Download on the App Store" style="width: 246px; height: 82px; vertical-align: middle; object-fit: contain;" />
  </a>
</div>

A lightweight macOS clipboard manager that lives in your menu bar.

## Features

<img align="right" width="300"  src="./docs/screenshot_menu.png">

- Clipboard history with rich content support
- Global hotkey (Cmd+Shift+V) to show history
- Number keys (1-9) for quick selection, with group navigation

## Requirements

- macOS 15 (Sequoia) or later
- Accessibility permission (for paste simulation and for reading the address of the current browser page when Ignored Pages are set)

## Preferences

![](docs/screenshot_app.png)

- **General** — launch at login, max history, sort order, paste shortcut, ignoring passwords and temporary content (copies marked with `org.nspasteboard.ConcealedType` or `org.nspasteboard.TransientType`)
- **Appearance** — icon style, inline/group item counts, character limits, inline images
- **History** — search, copy, and delete entries
- **Ignored Apps** — exclude apps from clipboard monitoring
- **Ignored Pages** — exclude browser pages (for example `passwords.google.com` or `chrome://password-manager`) from clipboard monitoring

# Acknowledgements

App inspired by [Clipy](https://github.com/Clipy/Clipy).
