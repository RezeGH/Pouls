# Installing Pouls

**English** · [Français](INSTALLATION.fr.md)

You need an iPhone running iOS 17 or later. To build the app yourself you also need a Mac with Xcode 15 or later. No Mac? Skip to [2c](#2c-no-mac-install-the-ipa-with-iloader) and use the .ipa from the [Releases](https://github.com/RezeGH/Pouls/releases) page. The app is shown in French or English depending on the iPhone's language.

## 1. Open and sign (once)
1. Double-click **Pouls.xcodeproj**.
2. Click **Pouls** at the very top of the left sidebar. In the middle you will see two targets: **Pouls** and **PoulsWidget**.
3. **Pouls** target → **Signing & Capabilities** tab → **Team** → **Add an Account…** → sign in with your Apple ID → choose **(Personal Team)**.
4. **PoulsWidget** target → same tab → **Team** → the same **(Personal Team)**.
5. If Xcode reports a *Bundle Identifier* error (already taken), don't change it in that tab: click the **Pouls** project (above the targets) → **Build Settings** tab → search for **APP_BUNDLE_ID** → replace `fr.pouls.live.app` with something unique, e.g. `com.yourname.pouls`. Both targets follow automatically.

Everything else (Bluetooth, background mode, Lock Screen, icon, dark mode, languages) is already set up.

## 2a. Install straight from Xcode (valid for 7 days)
1. Plug in the iPhone and tap **Trust**. Turn on **Settings → Privacy & Security → Developer Mode**.
2. At the top of Xcode, pick your iPhone, then **▶**.
3. If the iPhone refuses to open the app: **Settings → General → VPN & Device Management** → your Apple ID → **Trust**.

## 2b. Build an .ipa for SideStore
1. At the top of Xcode, pick the **Any iOS Device (arm64)** destination.
2. **Product → Build** (⌘B).
3. **Product → Show Build Folder in Finder**, then open `Products/Debug-iphoneos`.
4. Create a folder named **`Payload`** (capital P) and copy **Pouls.app** into it.
5. Right-click `Payload` → **Compress**, then rename `Payload.zip` to **`Pouls.ipa`**.
6. Put `Pouls.ipa` in the iPhone's Files app, for example through iCloud Drive. Avoid AirDrop: the iPhone then tries to install the app by itself and fails.
7. If Pouls was already installed from Xcode, delete it first.
8. In SideStore (with LocalDevVPN on): **My Apps → +** → `Pouls.ipa`. If SideStore asks whether to keep the app extensions, answer **yes**: that's the Lock Screen display.

Pouls uses 2 "App IDs" (the app + the Lock Screen extension) out of the 10 per week allowed on a free account, and only 1 of the 3 app slots.

> **SideStore sign-in is broken right now (January 2027).** Since late December 2026, Apple rejects SideStore's sign-in with error **-20970** ("Your account information was entered incorrectly"), even with the right password. It affects every SideStore version and there is no fix yet. If you're already signed in, don't sign out: installing and refreshing still work. Otherwise, use iloader (2c) until it's fixed. Progress is tracked in [SideStore#1882](https://github.com/SideStore/SideStore/issues/1882).

## 2c. No Mac: install the .ipa with iloader
iloader runs on macOS, Windows and Linux, and its sign-in works (the -20970 fix shipped in 2.4.8).
1. Download **Pouls.ipa** from the [Releases](https://github.com/RezeGH/Pouls/releases) page.
2. Install the latest [iloader](https://github.com/nab138/iloader/releases) (2.4.8 or later) on your computer.
3. Plug in the iPhone with a cable and tap **Trust**.
4. Open iloader, sign in with your Apple ID (a free one is fine), then install `Pouls.ipa`.
5. On the iPhone: **Settings → General → VPN & Device Management** → your Apple ID → **Trust**.

The app is signed for 7 days. After that, install the same .ipa again with iloader; if you don't delete the app first, your history is kept.

## 3. Use it
1. On first launch, enter your **date of birth**: it is used to calculate your max heart rate and your zones. You can change it later in settings (gear icon, top right).
2. Turn on heart rate sharing on your device. Fitbit Air: in **Google Health**, **Connections → your Air → Share heart rate**. Huawei, Garmin, Amazfit, Coros, Whoop: see **Settings → Turn on broadcasting for my watch** in Pouls. Chest straps need nothing.
3. In Pouls, tap **Connect a sensor**, then your band or watch.
4. Lock the iPhone: your heart rate stays on the Lock Screen and in the Dynamic Island. It goes away when you tap **Disconnect**. If nothing shows up, check **Settings → Pouls → Live Activities**.
5. After your session, turn sharing off to save battery.
