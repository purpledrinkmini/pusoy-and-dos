# Pusoy & Dos

**Created by [purpledrinkmini](https://github.com/purpledrinkmini)**

A high-contrast tabletop card game featuring **Pusoy Dos** and **Pusoy (13-Card Chinese Poker)** with **Pass & Play (up to 4 players)** and **1P vs CPU**, built with Flutter for **Android** and **macOS (Apple Silicon)**.

---

## Download & Install (For Friends)

### Android (`pusoy_and_dos.apk`) — 1-Click Direct Download
1. **[Download `pusoy_and_dos.apk` (v1.4.0)](https://github.com/purpledrinkmini/pusoy-and-dos/raw/main/releases/pusoy_and_dos.apk)** directly on your Android phone (or visit the **[Releases page](https://github.com/purpledrinkmini/pusoy-and-dos/releases/latest)**).
2. Tap the downloaded APK and allow **Install unknown apps** if prompted.
3. Launch **Pusoy & Dos** from your home screen!

### MacBook — Apple Silicon M1 / M2 / M3 / M4
1. Download and unzip **`Pusoy_and_Dos_Mac_AppleSilicon.zip`** (from the **[Releases page](https://github.com/purpledrinkmini/pusoy-and-dos/releases/latest)** or build locally from `macos_wrapper/`).
2. Drag **`Pusoy & Dos.app`** into your **Applications** folder.
3. **One-time first launch step** (since this app is not notarized through the Mac App Store, macOS may block it or say it is damaged until ad-hoc signed locally). Open **Terminal** and run:
   ```bash
   xattr -cr "/Applications/Pusoy & Dos.app" && codesign --force --deep --sign - "/Applications/Pusoy & Dos.app"
   ```
4. Double-click **Pusoy & Dos** from Applications — runs 100% offline!

---

## Features

- **Two Full Games**
  - **Pusoy Dos (Big Two)**: Shed all 13 cards first. Default playable hands are **Single, Pair, Two Pair, or 5-Card hands** (Straight < Flush < Full House < Four of a Kind + 1 < Straight Flush). In 5-card hands, **2s revert to standard poker value** (`A` high, `2` low) and **Flushes rank by highest card descending** (not suit order).
  - **Pusoy (13-Card Chinese Poker)**: Arrange 13 cards into **Front (3)**, **Middle (5)**, and **Back (5)** with live hand ranks, `Back ≥ Middle ≥ Front` foul detection, Auto-Arrange, optional **Extra Scoring Bonuses** (Scoops, Naturals, Royalties — toggleable to pure 1-point-per-row scoring on the **Pusoy Rules** page), and configurable **Rounds Before Restart** (1–20 or Endless).
- **Play Modes**
  - **1P vs CPU**: Play against 1–3 smart AI opponents.
  - **Pass & Play (2–4 Players)**: Local multiplayer on one device with editable player names, optional Human/CPU seat mix, and a full-screen privacy hand-off shield between turns.
- **High-Contrast Visual UI**
  - Obsidian dark felt surface, crisp white bold-bordered cards, instant **4-Color (`4C`) / Classic 2-Color (`2C`)** suit toggle.
  - Oversized **LAST HAND THROWN** centerpiece arena + **Recent Plays** feed in Pusoy Dos.
  - Large remaining card counts shown prominently above each player/CPU label.
- **Manual Hand Reordering**
  - Long-press and drag any card in your hand to reposition it, or toggle **`MOVE`** mode for tap-to-move and `◀` / `▶` nudging.
- **Customizable Rules Pages**
  - **Pusoy Dos Rules**: Toggle **3-Card Hands**, **Two Pair Hands**, **Reverse Suit Order**, and **Highlight Low Cards (≤ 3 Cards)**.
  - **Pusoy Rules**: Toggle **Extra Scoring Bonuses** (master switch or individual switches for **Scoops**, **Naturals**, and **Royalties**).

---

## Build From Source

Requires [Flutter](https://flutter.dev/) (`3.x` / Dart `3.x`).

```bash
# Run static analysis and all 20 unit/widget tests
flutter analyze
flutter test

# Build Android release APK
flutter build apk --release

# Build offline web bundle (used by macos_wrapper/)
flutter build web --release --no-web-resources-cdn
```
