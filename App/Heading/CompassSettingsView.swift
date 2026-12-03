import CompassCore
import SwiftUI
import UIKit

struct CompassSettingsView: View {
  let drive: DriveSessionController
  let showTour: () -> Void
  /// Present only in TestFlight test builds, so testers can tell which build they have.
  var testBuild = TestBuildIdentity(infoDictionary: Bundle.main.infoDictionary ?? [:])
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
  @Environment(\.accessibilityShowButtonShapes) private var showButtonShapes
  @AccessibilityFocusState private var closeFocused: Bool
  /// Take VoiceOver to a permission's row once its prompt is answered, since the Allow link that
  /// asked goes away.
  @AccessibilityFocusState private var locationRowFocused: Bool
  @AccessibilityFocusState private var motionRowFocused: Bool

  var body: some View {
    NavigationStack {
      Form {
        Section("Display") {
          NavigationLink("Appearance") { AppearanceSettingsView() }
        }
        Section("CarPlay") {
          NavigationLink("Live Activity") { LiveActivitySettingsView() }
        }
        // Each permission is one row that shows its status, explained in its footer as the other
        // settings are. A footer offers what changes the status: asking, for a permission not
        // asked yet, and under the last permission, the Settings app.
        Section {
          statusRow("Location", value: drive.setupStatus.permissionValue)
            .accessibilityFocused($locationRowFocused)
        } header: {
          Text("Permissions")
        } footer: {
          permissionFooter(
            drive.setupStatus.settingsDetail,
            ask: drive.setupStatus == .permissionRequired
              ? FooterAction(title: "Allow Location", hint: "Asks for location access.") {
                drive.askForLocationPermission()
              } : nil,
            last: drive.motionAccess == nil)
        }
        // A phone that doesn't report motion activity, as the simulator doesn't, has no row.
        if let motion = drive.motionAccess {
          Section {
            statusRow("Motion & Fitness", value: motion.permissionValue)
              .accessibilityFocused($motionRowFocused)
          } footer: {
            permissionFooter(
              motion.settingsDetail,
              ask: motion == .notDetermined
                ? FooterAction(
                  title: "Allow Motion & Fitness", hint: "Asks for Motion & Fitness access."
                ) { drive.askForMotionAccess() } : nil,
              last: true)
          }
        }
        Section {
          Button("Show Welcome Tour", action: showTour)
          if let url = Website.shortcutsURL {
            Link("Live Activity Shortcuts", destination: url)
              .foregroundStyle(.tint)
              .accessibilityHint("Opens the Compasslet website.")
          }
        } header: {
          Text("Help")
        } footer: {
          Text(
            "If the Live Activity doesn’t start with CarPlay, these shortcuts can start and end it."
          )
        }
        DiagnosticsSettingsSection()
        Section {
          if let url = SourceRepository.url {
            Link("View Source on GitHub", destination: url)
              // Links draw in the system blue (3.6:1 on these rows), not the accent, unless told.
              .foregroundStyle(.tint)
          }
        } header: {
          Text("About")
        } footer: {
          Text("Compasslet is open source under the MIT License.")
        }
        if let testBuild {
          Section {
            LabeledContent("Version") {
              Text(testBuild.versionAndBuild).foregroundStyle(.primary).textSelection(.enabled)
            }
            Link(destination: testBuild.commitURL) {
              LabeledContent {
                // The accent, as on the app's other links; links otherwise draw in the system
                // blue, 3.6:1 on these rows.
                Text(testBuild.shortCommit).foregroundStyle(.tint)
              } label: {
                // A fixed colour, since the relative .primary would take the link's colour.
                Text("Commit").foregroundStyle(Color.primary)
              }
            }
            .accessibilityLabel("Commit")
            .accessibilityValue(Text(testBuild.shortCommit).speechSpellsOutCharacters())
            .accessibilityHint("Opens the commit on GitHub.")
            .accessibilityAction(named: "Copy Commit") { copyCommit(testBuild) }
            .contextMenu {
              Button("Copy Commit", systemImage: "doc.on.doc") { copyCommit(testBuild) }
            }
          } header: {
            Text("Test Build")
          } footer: {
            Text("For TestFlight testing only.")
          }
        }
      }
      .navigationTitle("Settings")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
            .frame(minWidth: 44, minHeight: 44)
            // Filled with the accent: white on the light-mode plum, dark on the dark-mode pink,
            // where white would be only 2.14:1. The style is explicit so the fill doesn't
            // depend on how the toolbar chooses to draw a confirming button.
            .buttonStyle(.glassProminent)
            .foregroundStyle(Color.confirmActionLabel)
            .accessibilityFocused($closeFocused)
        }
      }
    }
    .task {
      closeFocused = true
    }
    .onChange(of: drive.setupStatus) { previous, status in
      if previous == .permissionRequired, status != .permissionRequired {
        locationRowFocused = true
      }
    }
    .onChange(of: drive.motionAccess) { previous, access in
      if previous == .notDetermined, access != .notDetermined, access != nil {
        motionRowFocused = true
      }
    }
  }

  /// What a permission's footer offers beneath its explanation, such as asking for it.
  private struct FooterAction {
    let title: String
    let hint: String
    let perform: () -> Void
  }

  /// Whether the Settings app can change a permission: one that is allowed, refused, approximate
  /// or off there. One not asked yet isn't listed there until Compasslet asks.
  private var settingsCanChangePermissions: Bool {
    drive.setupStatus == .ready || drive.setupStatus.canOpenSettings
      || drive.motionAccess == .authorized || drive.motionAccess == .denied
  }

  /// A permission's explanation, with what changes its status beneath: `ask` for a permission not
  /// asked yet, and under the `last` permission, the Settings app while it can change one.
  private func permissionFooter(_ detail: String, ask: FooterAction?, last: Bool) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(detail)
      if let ask { footerLink(ask) }
      if last, settingsCanChangePermissions,
        let url = URL(string: UIApplication.openSettingsURLString)
      {
        footerLink(
          FooterAction(
            title: "Open Settings to Change Permissions",
            hint: "Opens Compasslet’s page in the Settings app."
          ) { openURL(url) })
      }
    }
  }

  /// A link in a footer, in the footer's text size. A footer line is short, so the link's own
  /// label takes the standard tap height. Only its tint sets it apart from the footer's text, so
  /// Differentiate Without Color and Button Shapes underline it.
  private func footerLink(_ action: FooterAction) -> some View {
    Button(action: action.perform) {
      Text(action.title)
        .font(.footnote)
        .underline(differentiateWithoutColor || showButtonShapes)
        .frame(minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }
    .buttonStyle(.borderless)
    .foregroundStyle(.tint)
    .accessibilityHint(action.hint)
  }

  /// A permission row that shows its status, read by VoiceOver as one element, such as
  /// "Location, Allowed".
  private func statusRow(_ title: String, value: String) -> some View {
    LabeledContent(title) {
      Text(value).foregroundStyle(.primary)
    }
    .accessibilityElement(children: .combine)
  }

  /// Copies the full SHA, which the row shortens, and tells VoiceOver it worked.
  private func copyCommit(_ testBuild: TestBuildIdentity) {
    UIPasteboard.general.string = testBuild.commit
    AccessibilityNotification.Announcement("Commit copied").post()
  }
}

struct PhoneLocationReadout: View {
  let location: PhoneLocationController

  var body: some View {
    VStack(spacing: 8) {
      if let fix = location.location {
        let latitude = Self.coordinate(fix.coordinate.latitude, latitude: true)
        let longitude = Self.coordinate(fix.coordinate.longitude, latitude: false)
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 12) {
            coordinateText(latitude)
            coordinateText(longitude)
          }
          .fixedSize(horizontal: true, vertical: true)
          VStack(spacing: 4) {
            coordinateText(latitude)
            coordinateText(longitude)
          }
        }
        .font(.subheadline).monospacedDigit()
        if let city = location.city {
          Text(city)
        }
        if let elevation = location.elevation {
          Text("\(Self.formattedElevation(elevation)) Elevation")
            .accessibilityLabel("Elevation \(Self.formattedElevation(elevation, spoken: true))")
        } else {
          Text("Elevation unavailable").foregroundStyle(.primary)
        }
      } else {
        Text(location.approximate ? "Approximate location" : "Location unavailable")
          .foregroundStyle(.primary)
      }
    }
  }

  /// A coordinate component in its visual notation and in words for assistive technologies.
  struct Coordinate {
    let visual: String
    let spoken: String
  }

  private func coordinateText(_ coordinate: Coordinate) -> some View {
    Text(coordinate.visual).accessibilityLabel(coordinate.spoken)
  }

  /// Degrees, minutes and seconds with a hemisphere letter, plus the same value spoken in full.
  static func coordinate(_ degrees: Double, latitude: Bool) -> Coordinate {
    let totalSeconds = Int((abs(degrees) * 3600).rounded())
    let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0)).grouping(
      .never)
    let d = totalSeconds / 3600
    let m = totalSeconds / 60 % 60
    let s = totalSeconds % 60
    let hemisphere =
      latitude
      ? (degrees < 0 ? String(localized: "S") : String(localized: "N"))
      : (degrees < 0 ? String(localized: "W") : String(localized: "E"))
    let hemisphereName =
      latitude ? (degrees < 0 ? "south" : "north") : (degrees < 0 ? "west" : "east")
    let spokenParts = [
      latitude ? "Latitude" : "Longitude",
      "\(d) \(d == 1 ? "degree" : "degrees")",
      "\(m) \(m == 1 ? "minute" : "minutes")",
      "\(s) \(s == 1 ? "second" : "seconds")",
      hemisphereName,
    ]
    return Coordinate(
      visual:
        "\(Double(d).formatted(style))°\(Double(m).formatted(style))′\(Double(s).formatted(style))″ \(hemisphere)",
      spoken: spokenParts.joined(separator: " "))
  }

  /// Rounded elevation in the locale's unit; the spoken form names the unit in full.
  static func formattedElevation(_ meters: Double, spoken: Bool = false) -> String {
    let unit: UnitLength = Locale.current.measurementSystem == .us ? .feet : .meters
    let value = Measurement(value: meters, unit: UnitLength.meters).converted(to: unit)
    let formatter = MeasurementFormatter()
    formatter.unitOptions = .providedUnit
    formatter.unitStyle = spoken ? .long : .medium
    formatter.numberFormatter.maximumFractionDigits = 0
    return formatter.string(from: value)
  }
}

/// The phone's copy for Motion & Fitness access in Settings.
extension MotionAuthorization {
  /// The status beside "Motion & Fitness" in Settings.
  var permissionValue: String {
    switch self {
    case .authorized: "Allowed"
    case .notDetermined: "Not Set"
    case .denied: "Not Allowed"
    case .restricted: "Restricted"
    }
  }

  /// What Settings says about Motion & Fitness.
  var settingsDetail: String {
    switch self {
    case .authorized:
      "Motion activity helps tell when you’re driving, so Compasslet can better judge when to end the Live Activity. It isn’t saved."
    // Says why to allow it, since Allow Motion & Fitness follows.
    case .notDetermined:
      "Motion activity helps tell when you’re driving, so Compasslet can better judge when to end the Live Activity."
    // It can also be off for the whole iPhone, so this doesn't say where.
    case .denied:
      "Turn on Motion & Fitness in the Settings app so Compasslet can better judge when to end the Live Activity."
    case .restricted:
      "Motion & Fitness access is restricted by this device’s settings or management."
    }
  }
}
