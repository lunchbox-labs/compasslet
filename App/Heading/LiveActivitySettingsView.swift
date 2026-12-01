import CompassCore
import SwiftUI

/// How often a drive updates its Live Activity, and when the drive ends on its own after the car
/// leaves.
struct LiveActivitySettingsView: View {
  var store: LiveActivitySettingsStore = .shared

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
        Text("Auto-Stop")
      } footer: {
        Text(
          "How long a Live Activity continues after CarPlay disconnects. If you keep driving, the time starts once you stop or slow to a crawl. Until it ends, Compasslet keeps using your location. This uses more battery. Live Activities always end automatically after 8 hours."
        )
      }
    }
    .navigationTitle("Live Activity")
    .navigationBarTitleDisplayMode(.inline)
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
