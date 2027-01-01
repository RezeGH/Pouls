<img src="docs/icon.png" width="80" align="right" alt="">

# Pouls

[Version française](README.fr.md)

I got a Fitbit Air for the gym. It has no screen, so checking my heart rate between two sets meant unlocking the phone and digging through Google Health. Pouls is the app I wanted instead: it reads the band over Bluetooth and keeps the number on the lock screen and in the Dynamic Island.

<p align="center"><img src="docs/screenshots.png" width="720" alt="Pouls: app, Dynamic Island and lock screen"></p>

It should work with anything that implements the standard BLE Heart Rate profile (chest straps, watches that can broadcast HR), but I've only tested it with the Fitbit Air. There's a guide in the app for turning on broadcasting on Huawei, Garmin, Amazfit, Coros and Whoop watches, and a "show all devices" option for watches that don't advertise the heart rate service. The UI is in French or English depending on the phone's language.

## What it does

- live BPM with the current zone and % of max heart rate
- Live Activity on the lock screen and in the Dynamic Island
- a chart you can swipe between the last 2 minutes, the last hour and the last 24 hours (history is kept when the app is closed)
- min / max / average / duration and time spent in each zone for the current session
- reconnects on its own and keeps running in the background

## A few details

The app subscribes to the Heart Rate Measurement characteristic (`0x2A37`) with CoreBluetooth and handles both 8 and 16-bit values. The Fitbit is usually already connected to the phone through Google Health, so it doesn't show up in a normal scan; Pouls also looks at peripherals the system is already connected to.

Max heart rate uses the Tanaka formula (208 - 0.7 × age) rather than 220 - age, which is noticeably off for a lot of people. Age comes from the date of birth asked on first launch, so it updates on its own.

Optical sensors on the wrist get noisy when you grip a bar. Values outside 30-230 are dropped, and a jump of more than 25 bpm from one reading to the next is held back until the following reading confirms it. Zones also have a 3 bpm margin, otherwise the phone kept buzzing when the heart rate sat right on a boundary.

iOS marks a Live Activity as stale if it isn't updated for a while, so when the BPM doesn't change the app still re-sends it every 5 seconds. Without that, the lock screen showed "signal lost" while everything was fine.

Code is split between the app (`Pouls/`), the widget extension for the Live Activity (`PoulsWidget/`) and a small `Shared/` folder used by both.

## Building

Xcode 15+, iOS 17+.

Open `Pouls.xcodeproj`, pick your team under Signing & Capabilities for both targets (Pouls and PoulsWidget) and run it on your phone. If the bundle ID is taken, change `APP_BUNDLE_ID` in the project's build settings, both targets use it.

I don't pay for a developer account, so I install it with SideStore. The steps (and the usual 7-day signing limit) are in [docs/INSTALLATION.md](docs/INSTALLATION.md). If you don't have a Mac, grab the .ipa from [Releases](https://github.com/RezeGH/Pouls/releases) and install it with iloader (Windows and Linux work too).

Heads-up: since late December 2026 Apple rejects SideStore's sign-in with error -20970, even with a correct password. Until SideStore ships a fix, iloader is the way to go. Details in the install guide.

With a Fitbit Air, turn on heart rate sharing in Google Health first (Connections > your Air > Share heart rate). On a watch, turn on heart rate broadcasting (HR data broadcasts on Huawei, Broadcast Heart Rate on Garmin).

## Limits

- the BLE profile only carries heart rate, so no live SpO2, steps or stress
- a Live Activity can't run for more than about 8 hours
- wrist readings are less reliable during heavy grip

## Ideas for later

- rest timer between sets based on how fast the heart rate comes back down
- per-session summary saved to a history list

---

Not a medical device. Personal project, not affiliated with Google or Fitbit.
MIT license.
