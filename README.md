# WattSpirit iOS

An unofficial WattSpirit app for iPhone, built with SwiftUI and Swift Charts. English and French.

## What it does

- **Summary**: today or the last 7 days, with estimated cost. Touch a chart to read a value.
- **Trends**: 90 days as a heat map by hour, week or month, a forecast for tomorrow, and pages for daily use, a typical day, always-on power, off-peak use and temperature.
- **Settings**: your peak (HP) and off-peak (HC) rates and off-peak hours.
- **Sample data**: explore a made-up home from the sign-in screen, no account needed.

## How the numbers work

- Each reading is one minute at the reported watts. Costs multiply each minute by the HP or HC rate and leave out the standing charge.
- Days with under 90% of their readings are left out of averages and the forecast.
- The forecast replays up to five weeks with a small regression and three simple guesses, then uses whichever was closest. The app shows that method's average error. It needs about a month of readings.
- "Always on" is the power a day stays above 95% of the time.

## Weather and Apple Intelligence

- **Weather** is optional and uses WeatherKit. Add the WeatherKit capability to the app's identifier and target in Xcode first; it needs a paid Apple Developer account. Without it, the forecast uses past readings only.
- **Patterns** are measured in code. On devices with Apple Intelligence, the on-device model rewrites them as a short summary, which is dropped if it contains a number that wasn't measured.

## Development

Open `WattSpiritiOS.xcodeproj` in Xcode 26 or later and run on iOS 18.2 or later.
