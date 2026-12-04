# Agent instructions

## Checks

Run `bash scripts/check` from the repository root. It runs what the Check workflow runs and names
what this machine had to skip: the app build and simulator tests need macOS with Xcode 27.1, and
formatting and CompassCore need Swift 6.4 (`bash scripts/swift-style format` applies the
formatting). Simulator tests inject heading and location input, so physical sensors, CarPlay and
Live Activity rendering need the device checks on the
[Development](wiki/Developer-Development.md#device-validation) wiki page.
