> **Modified fork of WorkTweaks.** All subscription, paywall and redeem-code code is removed and every feature is free. The original developer's promotion (TikTok, paid sign-in site, support chats) and the paid Plus/Pro package repos (online-game cheat packages) are removed. Distributed under the AGPL-3.0, per §5(a).

<p align="center">
  <img src="icon-rounded.png" width="160" alt="WorkTweaks icon">
</p>

<h1 align="center">WorkTweaks</h1>

<p align="center">
  A MobileGestalt tweak app for iOS 18, 26 &amp; 27 — unlock your device's hidden features without a jailbreak, powered by the <strong>worse_query</strong> sandbox escape.
</p>

<p align="center">
  WorkTweaks is an original app by Adnan. This repository also documents its companion signer, <strong>Signed Apps</strong> — the two apps are separate projects with separate credits and separate licenses, listed below.
</p>

---

## Features

- MobileGestalt tweaks and a CacheExtra editor, with snapshots and restore.
- App data and diagnostics tools, file sharing, and save backups.
- Wallpaper import and creation, app icons, and system customization.

## Compatibility

Some iOS 18 and 26 builds have partial support. Supported iOS 27 builds run through iOS 27.3 Beta 1; iOS 27.3 Beta 2 and later are unsupported. Check the app's License & Credits screen for exact supported builds. Back up your device before applying changes.

## Companion app — Signed Apps

**Signed Apps** (by adnan.120hz) is the companion signer for WorkTweaks: an on-device app that signs IPAs with your own Apple ID — GrandSlam sign-in and anisette, provisioning (certificate, App ID, and the App Group WorkTweaks needs) under your own team, then in-app signing and export of the signed IPA.

Signed Apps is a **separate, closed-source app**. Its repository is **private** and its source code is not published here or anywhere else — see its own license section below. It is documented in this README only so WorkTweaks users know what it is and which terms apply to it.

## Credits

The two apps' credits are kept separate — they are different projects built on different work.

### WorkTweaks

| Project | Author | What it provides | License |
| --- | --- | --- | --- |
| [worse_query](https://github.com/forcequitOS/worse_query) | ForceQuit OS | The core system: the sandbox escape and MobileGestalt access this whole app is built on | GPL-3.0 |
| [mond](https://github.com/rooootdev/mond) | rooootdev | CacheExtra key knowledge — the tweak-key research the WorkTweaks tweak catalog is built on | AGPL-3.0 |
| [Nugget](https://github.com/leminlimez/Nugget) | leminlimez | The file-based CacheData pattern method used by Enable iPadOS Mode (MobileGestaltCacheDataTweak). | AGPL-3.0 |
| [WorkSlop](https://github.com/adnan120hz/WorkSlop-Mobile-New) | adnan120hz | The iOS 18 icon pack (WebClip) method, and the original partial-restore engine the six v8.0 features were first built on | AGPL-3.0 |
| [Golden Nugget Engine](https://github.com/GoldensHQ/GoldenNugget-mobile) | GoldensHQ | The partial-restore method and engine behind the six v8.0 features (Disable/Enable Thermal, Show/Delete Supervision, Disable OTA, iOS 18 Icon): protective backup pull, prune, MBFile rows and MBDB synthesis | AGPL-3.0 |
| [3105](https://github.com/YangJiiii/3105) | YangJiii | Reference & Patch Files | GPL-3.0 |
| [iOS 18 icon pack](https://github.com/catwithabaloon/iOS-18-icon-pack) | catwithabaloon | Icon artwork | GPL-3.0 |
| Cowabunga Lite | leminlimez | WebClip method | GPL-3.0 |
| Xo File | — | Reference — cache data cleaner | — |
| [Pocket Poster](https://github.com/leminlimez/Pocket-Poster) | leminlimez | Reference — video-to-wallpaper (CAML) builder used by the PosterBoard wallpaper maker | GPL-3.0 |
| [CAPlayground](https://github.com/CAPlayground/CAPlayground) | CAPlayground | Reference — PosterBoard wallpaper format the maker was verified against | — |
| [Erosion-CN](https://github.com/Kianuni/Erosion-CN) | Kianuni | Reference — Splash Ad Cache Lock mechanism (ad SDK cache lock, save vault, diagnostics, Wi-Fi file sharing, Voice Memos export, AI cache probes) | GPL-3.0 |
| [WCMigrate](https://github.com/yangokok886/WCMigrate) | yangokok886 | Reference — APFS save-vault idea (clonefile staging, atomic swap with rollback) | GPL-3.0 |
| [Aircard](https://github.com/adnan120hz/aircard-ios) | Adnan | Get Pairing File + Local Dev VPN tunnel — the on-device pairing Airlift uses to reach the device | — |
| Siri AI Method | Toto | Reference — turn on new Siri AI (CacheData line edit + device spoof) | — |
| Respring technique — @neonmodder123 | @neonmodder123 | Developer of the web-based respring approach used by this app (via mond). | — |
| Respring technique — @skadz108 | @skadz108 | Swift implementation of the respring web view (via mond / jailbreak.party). | — |
| defrosty | — | Beta Tester Team | — |

### Signed Apps

| Project | Author | What it provides | License |
| --- | --- | --- | --- |
| [iLoader](https://iloader.app) | iLoader team | System — Signed Apps implements iLoader's signing system on-device: the same isideload-based flow (GrandSlam sign-in, anisette, provisioning with App Groups, and signing) | — |
| SideInstaller | FrizzleM | Implementation — the code Signed Apps was built from | Custom (see below) |
| isideload | Nicholas Sharp | Core — the Rust library for Apple ID sign-in and provisioning | MIT |

**Original developer (both apps):** Adnan — [GitHub @adnan120hz](https://github.com/adnan120hz)

## License

### WorkTweaks — AGPL-3.0 (open source)

WorkTweaks is free software, licensed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** — see [LICENSE](LICENSE) for the full text.

Why AGPL and not plain GPL: the core system (worse_query) is GPL-3.0, but the CacheExtra key knowledge from mond and the CacheData method from Nugget are AGPL-3.0. GPLv3 code may be combined into an AGPLv3 work (GPLv3 §13), and the AGPL terms then apply to the combined work as a whole — so WorkTweaks is distributed under AGPL-3.0. The same applies to the wallpaper-maker format knowledge from Pocket Poster (GPL-3.0).

### Signed Apps — proprietary (NOT open source)

Signed Apps is **not open source**. It is closed-source software under a **custom license** (Copyright 2026 Adnan):

- Personal, non-commercial use only. Commercial use is prohibited.
- The source code is not published; the app's repository is private.
- Redistribution of the app is not permitted except as the developer authorizes.

These terms mirror the license of SideInstaller by FrizzleM, the implementation Signed Apps was built from, whose license likewise allows personal, non-commercial use and prohibits commercial use. One component inside Signed Apps is open source: its core, **isideload** by Nicholas Sharp, is MIT-licensed, and that MIT license applies to isideload itself — it does not make Signed Apps open source.

The AGPL-3.0 license above covers **WorkTweaks only**. It does not apply to Signed Apps, and Signed Apps' custom license does not apply to WorkTweaks.

## Install

WorkTweaks is distributed as an unsigned IPA. Use a signer that provisions the required App Group under your own team, or run the IPA as a guest in LiveContainer.

**Option 0 — SideStore source (on-device, recommended).** This repo is a SideStore/AltStore source. In **SideStore**, open **Sources**, tap **+**, and add:

```
https://raw.githubusercontent.com/s0las16/worktweaks-free/main/apps.json
```

Then open **WorkTweaks Free** from the source and tap **Get**. SideStore signs it with your own Apple ID, registering the App Group under your team, and shows updates when a new release is added to the source. The same URL works in AltStore. Refresh the app in SideStore every 7 days if you use a free Apple ID.

**Option 1 — [iLoader](https://iloader.app) (desktop).** Sign in, connect your device over USB, and choose **Install IPA**.

**Option 2 — [SideInstaller](https://github.com/FrizzleM/SideInstaller) (desktop).** Sign in and choose **Install IPA**.

**Option 3 — Feather (on-device).** Install with **Feather** — the on-device IPA signer. Import the WorkTweaks `.ipa` into Feather, sign it with your own Apple ID, and install it.

**Option 4 — LiveContainer (on-device, no signing).** Install with **LiveContainer** — import the WorkTweaks `.ipa` into the LiveContainer app and launch it from inside LiveContainer. No Apple ID sign-in or signing is required; the app runs as a guest inside LiveContainer.

**Signing limitation:** KSign, shared/free ESign certificates, and Sideloadly cannot provision the required App Group. ESign can install an IPA already signed with the correct App Group.

## Building & signing notes

- Every push to `main` builds an unsigned IPA in GitHub Actions (artifact `WorkTweaks-unsigned-ipa`).
- The Xcode target is intentionally still named `worse_query` — only the display name is WorkTweaks.
- The app must keep an App Group entitlement when signed. WorkTweaks reads its App Group dynamically from the entitlements of the running process at runtime (with multi-group fallback), so signer-rewritten bundle ids and team-suffixed groups work automatically.
- Use at your own risk — tweaks modify system files. Keep your original backup.
