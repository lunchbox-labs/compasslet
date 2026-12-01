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
  /// Whether the alert that confirms Auto-Stop at Never is showing.
  @State private var confirmingNever: Bool
  @Environment(\.scenePhase) private var scenePhase

  /// `confirmingNever` opens the screen with the alert showing, as for a screenshot.
  init(
    store: LiveActivitySettingsStore = .shared,
    motion: any MotionActivitySensor = DeviceMotionActivitySensor.shared,
    confirmingNever: Bool = false
  ) {
    self.store = store
    self.motion = motion
    _confirmingNever = State(initialValue: confirmingNever)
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
        choices(LiveActivityAutoStop.allCases, keyPath: \.autoStop, title: \.title) { choice in
          if choice == .never, store.preferences.autoStop != .never {
            confirmingNever = true
          } else {
            store.update { $0.autoStop = choice }
          }
        }
      } header: {
        Text("Auto-Stop")
      } footer: {
        Text(
          "How long the Live Activity keeps going after CarPlay disconnects and you stop driving. Uses location, and more battery, until it ends."
        )
      }
      if motion.isAvailable { motionDetection }
    }
    .alert("Never Auto-Stop?", isPresented: $confirmingNever) {
      Button("Use Never") { store.update { $0.autoStop = .never } }
      Button("Cancel", role: .cancel) {}
    } message: {
      // Under Never, walking away doesn't end it either.
      if motion.isAvailable, store.preferences.motionDetection {
        Text(
          "The Live Activity keeps running, using your location, until you end it or 8 hours after it started. Motion Detection won’t end it."
        )
      } else {
        Text(
          "The Live Activity keeps running, using your location, until you end it or 8 hours after it started."
        )
      }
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
      if store.preferences.autoStop == .never {
        Text(
          "Tells a stop at a light from walking away from the car. With Auto-Stop at Never, it doesn’t end the Live Activity. Motion activity isn’t saved."
        )
      } else {
        Text(
          "Tells a stop at a light from walking away from the car, so the Live Activity can end soon after you leave. Motion activity isn’t saved."
        )
      }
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
  /// Tapping a row saves its choice, unless `select` handles it instead.
  private func choices<Value: Hashable>(
    _ choices: [Value], keyPath: WritableKeyPath<LiveActivityPreferences, Value>,
    title: KeyPath<Value, String>, select: ((Value) -> Void)? = nil
  ) -> some View {
    ForEach(choices, id: \.self) { choice in
      let selected = store.preferences[keyPath: keyPath] == choice
      Button {
        if let select { select(choice) } else { store.update { $0[keyPath: keyPath] = choice } }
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
