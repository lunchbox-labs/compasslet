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
  @AccessibilityFocusState private var closeFocused: Bool
  /// Takes VoiceOver to the Motion & Fitness row once its prompt is answered, since the Allow
  /// button that asked goes away.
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
        // Each permission is one row, explained in its footer as the other settings are. The
        // row shows its status, or is itself the button for the action that changes it.
        Section {
          if let value = drive.setupStatus.permissionValue {
            statusRow("Location", value: value)
          } else if drive.setupStatus == .permissionRequired {
            actionRow("Location", action: "Allow", hint: "Asks for location access.") {
              drive.askForLocationPermission()
            }
          } else if drive.setupStatus.canOpenSettings {
            openSettingsRow("Location", hint: drive.setupStatus.openSettingsHint)
          }
        } header: {
          Text("Permissions")
        } footer: {
          permissionFooter(drive.setupStatus.settingsDetail, last: drive.motionAccess == nil)
        }
        // A phone that doesn't report motion activity, as the simulator doesn't, has no row.
        if let motion = drive.motionAccess {
          Section {
            Group {
              if let value = motion.permissionValue {
                statusRow("Motion & Fitness", value: value)
              } else if motion == .notDetermined {
                actionRow(
                  "Motion & Fitness", action: "Allow", hint: "Asks for Motion & Fitness access."
                ) { drive.askForMotionAccess() }
              } else {
                openSettingsRow(
                  "Motion & Fitness",
                  hint: "Opens Compasslet’s page in the Settings app to allow Motion & Fitness.")
              }
            }
            .accessibilityFocused($motionRowFocused)
          } footer: {
            permissionFooter(motion.settingsDetail, last: true)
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
    .onChange(of: drive.motionAccess) { previous, access in
      if previous == .notDetermined, access != .notDetermined, access != nil {
        motionRowFocused = true
      }
    }
  }

  /// Whether the permissions offer a way to change them in the Settings app: something is allowed,
  /// which someone may want to turn off, and no row already shows Open Settings.
  private var offersChangeInSettings: Bool {
    let allowed = drive.setupStatus == .ready || drive.motionAccess == .authorized
    let rowOpensSettings = drive.setupStatus.canOpenSettings || drive.motionAccess == .denied
    return allowed && !rowOpensSettings
  }

  /// A permission's explanation, followed under the last permission by the link to change them
  /// in the Settings app when `offersChangeInSettings`.
  @ViewBuilder private func permissionFooter(_ detail: String, last: Bool) -> some View {
    if last, offersChangeInSettings, let url = URL(string: UIApplication.openSettingsURLString) {
      VStack(alignment: .leading, spacing: 0) {
        Text(detail)
        Link("Open Settings to Change Permissions", destination: url)
          .foregroundStyle(.tint)
          // A footer line is short, so the link gets the standard tap height.
          .frame(minHeight: 44, alignment: .leading)
          .contentShape(Rectangle())
          .accessibilityHint("Opens Compasslet’s page in the Settings app.")
      }
    } else {
      Text(detail)
    }
  }

  /// A permission row that shows its status, read by VoiceOver as one element, such as
  /// "Location, Allowed".
  private func statusRow(_ title: String, value: String) -> some View {
    LabeledContent(title) {
      Text(value).foregroundStyle(.primary)
    }
    .accessibilityElement(children: .combine)
  }

  /// A permission row that is itself the button for its action, so the whole row takes a tap and
  /// it stays the height of the other rows, with the action as a pill in place of the status.
  /// VoiceOver reads the row as one button named from what it shows, such as "Location, Allow",
  /// and Voice Control answers to the action or the permission.
  private func actionRow(
    _ title: String, action: String, hint: String, perform: @escaping () -> Void
  ) -> some View {
    Button(action: perform) {
      LabeledContent {
        PermissionActionPill(title: action)
      } label: {
        Text(title).foregroundStyle(Color.primary)
      }
      .contentShape(Rectangle())
    }
    .accessibilityHint(hint)
    .accessibilityInputLabels([Text(action), Text(title)])
  }

  @ViewBuilder private func openSettingsRow(_ title: String, hint: String) -> some View {
    if let url = URL(string: UIApplication.openSettingsURLString) {
      actionRow(title, action: "Open Settings", hint: hint) { openURL(url) }
    }
  }

  /// Copies the full SHA, which the row shortens, and tells VoiceOver it worked.
  private func copyCommit(_ testBuild: TestBuildIdentity) {
    UIPasteboard.general.string = testBuild.commit
    AccessibilityNotification.Announcement("Commit copied").post()
  }
}

/// A permission row's action in place of its status: tinted text on a faint pill. The pill is
/// drawn past the text's height so the row stays the height of the other rows. Increase Contrast
/// and Differentiate Without Color outline it too, since the faint fill barely shows against the
/// row. At the accessibility sizes, where the row stacks and the text can wrap, it is a rounded
/// rectangle around the text instead, so wrapped text stays inside its shape.
private struct PermissionActionPill: View {
  let title: String
  // Grow with the text so the pill keeps its proportions at large sizes.
  @ScaledMetric(relativeTo: .body) private var horizontalInset = 12
  @ScaledMetric(relativeTo: .body) private var verticalInset = 6
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    let text = Text(title).foregroundStyle(.tint).padding(.horizontal, horizontalInset)
    if dynamicTypeSize.isAccessibilitySize {
      text
        .padding(.vertical, verticalInset)
        .background { decoration(RoundedRectangle(cornerRadius: 12, style: .continuous)) }
    } else {
      text.background { decoration(Capsule()).padding(.vertical, -verticalInset) }
    }
  }

  private func decoration(_ shape: some Shape) -> some View {
    ZStack {
      shape.fill(.tint.opacity(0.18))
      if contrast == .increased || differentiateWithoutColor {
        shape.stroke(.tint, lineWidth: 1)
      }
    }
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
  /// The status beside "Motion & Fitness" in Settings, or nil where an action takes its place.
  var permissionValue: String? {
    switch self {
    case .authorized: "Allowed"
    case .restricted: "Restricted"
    case .notDetermined, .denied: nil
    }
  }

  /// What Settings says about Motion & Fitness.
  var settingsDetail: String {
    switch self {
    case .authorized:
      "Motion activity helps tell when you’re driving, so Compasslet can better judge when to end the Live Activity. It isn’t saved."
    case .notDetermined: "Motion & Fitness permission has not been granted yet."
    // It can also be off for the whole iPhone, so this doesn't say where.
    case .denied:
      "Allow Motion & Fitness so Compasslet can better judge when to end the Live Activity."
    case .restricted:
      "Motion & Fitness access is restricted by this device’s settings or management."
    }
  }
}
