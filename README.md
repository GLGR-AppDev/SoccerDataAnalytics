# Soccer Data Analytics

An iPhone, Apple Watch and Mac app, in development, for youth soccer players and their coaches. It brings wearable sensor data, training plans and game stats together in one place.

This repository is a **showcase**: the README and two self-contained modules. The full application is private.

## The problem

Youth players' data ends up scattered: sensor readings in one app, the training plan in a document, game stats in another export. That makes it hard to see whether practice is showing up in games.

## What the app is being built to do

- **Sensor sessions:** read data from wearable sensors over Bluetooth and summarise each session.
- **Training plans:** show the week, the phase and today's exercises, with one tap to mark an exercise done.
- **Game stats:** import exports from a game tracker and chart each stat over time.
- **Apple Watch:** quick tagging from the sideline.

## Architecture (full app)

- **Apps:** SwiftUI for iPhone, Apple Watch and Mac, sharing one Swift package.
- **Storage:** SwiftData, on the device.
- **Sensors:** Core Bluetooth. Every write to a sensor has to pass a single allowlist check, covered by tests.
- **Charts:** Swift Charts.

## What's in this repository

| File | What it shows |
|---|---|
| `Sources/SoccerDataKit/MessagePack.swift` | A small MessagePack decoder with no dependencies. Truncated or invalid data throws an error. |
| `Sources/SoccerDataKit/GameStatsImport.swift` | Reads game stats from CSV or JSON. Any numeric column it doesn't recognise becomes a stat, so new metrics need no code change. |
| `Tests/SoccerDataKitTests/` | Tests for both, using made-up data. |

Run the tests (needs Xcode):

```bash
swift test
```

## Status

Early development. The app has not been released.

---
Source shown for review only. All rights reserved.
