import CompassCore
import SwiftUI
import UIKit

/// How often a drive updates its Live Activity, when the drive ends on its own after the car
/// leaves, and whether it reads motion activity to tell.
struct LiveActivitySettingsView: View {
  let store: LiveActivitySettingsStore
  let motion: any MotionActivitySensor
  /// Motion & Fitness access as last read after asking for it or returning to the app. Until
  /// then the view reads it from the sensor.
  @State private var answeredMotionAccess: MotionAuthorization?
  /// Whether access is being asked for, so the system's prompt may be showing.
  @State private var isAskingForMotionAccess = false
  /// Whether the popover that explains when the Auto-Stop time starts is showing.
  @State private var showingAutoStopInfo: Bool
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  /// `showingAutoStopInfo` opens the screen with the Auto-Stop popover showing, as for a
  /// screenshot.
  init(
    store: LiveActivitySettingsStore = .shared,
    motion: any MotionActivitySensor = DeviceMotionActivitySensor.shared,
    showingAutoStopInfo: Bool = false
  ) {
    self.store = store
    self.motion = motion
    _showingAutoStopInfo = State(initialValue: showingAutoStopInfo)
  }

  private var motionAccess: MotionAuthorization { answeredMotionAccess ?? motion.authorization }

  var body: some View {
    Form {
      Section {
        choices(LiveActivityUpdateFrequency.allCases, keyPath: \.updateFrequency, title: \.title)
      } header: {
        Text("Update Frequency")
      } footer: {
        Text(
          "How often, at most, the Live Activity gets a new direction. iOS doesn’t always show each update right away."
        )
      }
      Section {
        choices(LiveActivityAutoStop.allCases, keyPath: \.autoStop, title: \.title)
      } header: {
        HStack {
          Text("Auto-Stop")
          Spacer()
          Button {
            showingAutoStopInfo = true
          } label: {
            Image(systemName: "info.circle")
              .frame(minWidth: 44, minHeight: 44)
              .contentShape(Rectangle())
          }
          .foregroundStyle(.tint)
          .accessibilityLabel("About Auto-Stop")
          .popover(isPresented: $showingAutoStopInfo) {
            // Fits the text exactly, and scrolls only at the largest text sizes, where it is
            // taller than the room the popover has.
            ViewThatFits(in: .vertical) {
              autoStopInfo
              ScrollView { autoStopInfo }
            }
            // A fixed width, so the text wraps when the popover measures it.
            .frame(width: 320)
            .presentationCompactAdaptation(.popover)
          }
        }
      } footer: {
        Text(
          "How long the Live Activity keeps going after CarPlay disconnects. Uses location, and more battery, until it ends. 8 hours is the longest iOS allows a Live Activity."
        )
      }
      if motion.isAvailable { motionDetection }
    }
    .navigationTitle("Live Activity")
    .navigationBarTitleDisplayMode(.inline)
    // Access can be undecided though the choice is on, as after a reset of the privacy settings.
    .task { if store.preferences.motionDetection { await askForMotionAccess(announcing: false) } }
    .onChange(of: scenePhase) { _, phase in
      // Back from the Settings app, where access may have changed. The system's prompt makes the
      // app inactive too, and its answer is read when the asking returns.
      if phase == .active, !isAskingForMotionAccess {
        answeredMotionAccess = motion.authorization
      }
    }
  }

  private var autoStopInfo: some View {
    Text(
      "The time starts once CarPlay disconnects and you stop or slow to a crawl, and starts over whenever you drive again. Choose a longer time if the Live Activity ends in heavy traffic or at long stops."
    )
    // The popover is declared in the section header, so it would take the header's style.
    .font(.body)
    .fontWeight(.regular)
    .foregroundStyle(Color.primary)
    .fixedSize(horizontal: false, vertical: true)
    // Clear of the popover's rounded corners, with a little less at the accessibility sizes
    // so long words still fit the fixed width.
    .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? 16 : 24)
    .padding(.vertical, 20)
  }

  private var motionDetection: some View {
    Section {
      Toggle(
        "Motion Detection",
        isOn: Binding(
          get: { store.preferences.motionDetection },
          set: { isOn in
            store.update { $0.motionDetection = isOn }
            if isOn { Task { await askForMotionAccess(announcing: true) } }
          }))
      if store.preferences.motionDetection {
        switch motionAccess {
        case .denied:
          Text(Self.motionAccessOff)
          if let url = URL(string: UIApplication.openSettingsURLString) {
            Link("Open Settings", destination: url).foregroundStyle(.tint)
          }
        case .restricted:
          Text(Self.motionAccessRestricted)
        case .notDetermined:
          // Asked for and still undecided. While the system's prompt shows, nothing is said.
          if answeredMotionAccess == .notDetermined, !isAskingForMotionAccess {
            Text(Self.motionAccessUndecided)
            Button("Allow Access") { Task { await askForMotionAccess(announcing: true) } }
              .foregroundStyle(.tint)
          }
        case .authorized:
          EmptyView()
        }
      }
    } footer: {
      Text(
        "Helps tell when you’re driving, so Auto-Stop can better judge when to end the Live Activity. Motion activity isn’t saved."
      )
    }
  }

  // Motion & Fitness can also be off for the whole iPhone, so this doesn't say where.
  private static let motionAccessOff = "Motion & Fitness access is off, so motion isn’t used."
  private static let motionAccessRestricted =
    "Motion & Fitness access is restricted on this iPhone, so motion isn’t used."
  private static let motionAccessUndecided =
    "Compasslet doesn’t have Motion & Fitness access yet, so motion isn’t used."

  /// Asks for access while it is undecided. After the switch or Allow Access, it then tells
  /// VoiceOver when motion still isn't used, since the row that says so appears away from the
  /// control. Opening the screen says nothing, since the row is already there to read.
  private func askForMotionAccess(announcing: Bool) async {
    isAskingForMotionAccess = true
    await motion.requestAuthorization()
    isAskingForMotionAccess = false
    let access = motion.authorization
    answeredMotionAccess = access
    guard announcing, store.preferences.motionDetection else { return }
    switch access {
    case .authorized: break
    case .denied: AccessibilityNotification.Announcement(Self.motionAccessOff).post()
    case .restricted: AccessibilityNotification.Announcement(Self.motionAccessRestricted).post()
    case .notDetermined:
      AccessibilityNotification.Announcement(Self.motionAccessUndecided).post()
    }
  }

  /// One row per choice, with a checkmark on the selected one, as on the appearance editors.
  private func choices<Value: Hashable>(
    _ choices: [Value], keyPath: WritableKeyPath<LiveActivityPreferences, Value>,
    title: KeyPath<Value, String>
  ) -> some View {
    ForEach(choices, id: \.self) { choice in
      let selected = store.preferences[keyPath: keyPath] == choice
      Button {
        store.update { $0[keyPath: keyPath] = choice }
      } label: {
        HStack {
          Text(choice[keyPath: title])
            .foregroundStyle(Color.primary)
          Spacer()
          if selected {
            Image(systemName: "checkmark").accessibilityHidden(true)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
  }
}

extension LiveActivityUpdateFrequency {
  var title: String {
    switch self {
    case .everySecond: "Every Second"
    case .everyFiveSeconds: "Every 5 Seconds"
    case .everyFifteenSeconds: "Every 15 Seconds"
    }
  }
}

extension LiveActivityAutoStop {
  var title: String {
    switch self {
    case .oneMinute: "1 Minute"
    case .fiveMinutes: "5 Minutes"
    case .fifteenMinutes: "15 Minutes"
    case .never: "Never"
    }
  }
}
