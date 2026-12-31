# WattSpirit iOS

Unofficial WattSpirit client for iOS with native SwiftUI and Swift Charts.

## Features

- Sign in against the WattSpirit API and browse minute-level P1 consumption.
- Long-range analysis presets (7 days → 1 year) with timeline, day overlay, daily, and monthly charts.
- HP / HC tariff settings with automatic energy split and cost estimates.
- Native UI following Apple Human Interface Guidelines (`TabView`, inset grouped lists, forms).

## Tariff & cost model

Each minute sample is converted to kWh assuming one reading per minute. Samples are classified as **HC** or **HP** using the off-peak window configured in **Settings**. Estimated cost = ∑(kWh × rate) per tariff band.

Default HC window: 22:00–06:00. Adjust rates and hours to match your contract.

## Development

Open `WattSpiritiOS.xcodeproj` in Xcode 18+ (iOS 18.2 deployment target) and run on an iPhone simulator.