# Agent instructions

Before working in this repository, read and follow these shared Lunchbox Labs documents:

- [Common agent guidance](https://github.com/lunchbox-labs/.github/blob/main/agent-guidance/common.md)
- [Workflow conventions](https://github.com/lunchbox-labs/.github/blob/main/agent-guidance/workflows.md)
- [iOS app conventions](https://github.com/lunchbox-labs/.github/blob/main/agent-guidance/ios-apps.md)
- [Agent tooling conventions](https://github.com/lunchbox-labs/.github/blob/main/agent-guidance/agent-tooling.md)

Read these documents explicitly; GitHub does not automatically inherit them into this repository.

## Checks

Run `bash scripts/check` from the repository root. It runs what the Check workflow runs and names
what this machine had to skip: the app build and simulator tests need macOS with Xcode 27.1, and
formatting and CompassCore need Swift 6.4 (`bash scripts/swift-style format` applies the
formatting). Simulator tests inject heading and location input, so physical sensors, CarPlay and
Live Activity rendering need the device checks on the
[Development](wiki/Developer-Development.md#device-validation) wiki page.

## Copy

Title case for labels and titles is checked. Keep explanations, questions, status messages and
spoken accessibility prose in sentence case. When prose names a control, use that control's
exact label, and keep accessible names matching visible labels.

## Reviews

For user-facing copy, navigation, settings, or behavior changes, delegate an independent pass to
`user-experience-reviewer`. For accessibility, appearance/layout, location lifecycle, CarPlay, or
Live Activity changes, also use `accessibility-platform-reviewer`. Contributor tooling and
unrelated internal changes need neither. Give reviewers the diff, the intended user task, and any
screenshots or test evidence.

## State machines

The [State Machines](wiki/Developer-State-Machines.md) wiki page maps the flags, enums, tasks and
timers that decide what a drive, the Live Activity, CarPlay or a permission prompt does next.
Before changing code that keeps state across timers, tasks or app and scene lifecycles, find its
machine there, or add one, and update its states, transitions and diagrams in the same pull
request. Prefer one explicit state value, such as an enum with associated data, over another flag.

Test every transition the change adds or alters through observable behavior: failure and denial,
relaunch, backgrounding and return, and competing signals in either order. Report any you couldn't
exercise. A reachable state the app doesn't handle gets a `bug` issue and an entry in the page's
failure states; a change that fixes one marks it fixed with its pull request.

## Wiki and screenshots

Edit the wiki in the `wiki` folder; merging to `main` publishes it. When a screen or state
changes, update its entry in `AppTests/ScreenshotTests.swift`. To capture screens, add the
`screenshots` label to a pull request or run Actions → Screenshots; use those captures for
mock-ups rather than pushing branches to produce them.
