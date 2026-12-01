import CompassCore
import Foundation
import Testing

@Test func liveActivityPreferencesStartAsTheBehaviourBeforeTheSettings() {
  let standard = LiveActivityPreferences()
  #expect(standard.updateFrequency == .everySecond)
  #expect(standard.updateFrequency.interval == 1)
  #expect(standard.autoStop == .oneMinute)
  #expect(standard.autoStop.delay == 60)
  #expect(!standard.motionDetection)
  // Nothing saved yet, as for everyone before the settings existed.
  #expect(LiveActivityPreferences.decode(nil) == standard)
}

@Test func liveActivityChoicesGiveTheirIntervalsAndDelays() {
  #expect(LiveActivityUpdateFrequency.allCases.map(\.interval) == [1, 5, 15])
  #expect(LiveActivityAutoStop.allCases.map(\.delay) == [60, 300, 900, nil])
}

@Test func liveActivityPreferencesRoundTripAndRecoverFromBadStorage() throws {
  var chosen = LiveActivityPreferences()
  chosen.updateFrequency = .everyFifteenSeconds
  chosen.autoStop = .never
  chosen.motionDetection = true
  let data = try JSONEncoder().encode(chosen)
  #expect(LiveActivityPreferences.decode(data) == chosen)
  // The stored form keeps its raw values, so saved choices keep their meaning.
  let stored = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
  #expect(stored.keys.sorted() == ["autoStop", "motionDetection", "refreshRate"])
  #expect(stored["refreshRate"] as? Int == 15)
  #expect(stored["autoStop"] as? Int == 0)
  #expect(stored["motionDetection"] as? Bool == true)
  // A missing key, or a value this version doesn't know, keeps the standard choice for it alone.
  #expect(
    LiveActivityPreferences.decode(Data(#"{"autoStop":300}"#.utf8)).updateFrequency == .everySecond)
  let unknown = LiveActivityPreferences.decode(Data(#"{"refreshRate":2,"autoStop":300}"#.utf8))
  #expect(unknown.updateFrequency == .everySecond)
  #expect(unknown.autoStop == .fiveMinutes)
  // Choices saved before motion detection existed, or with something else under its key, leave
  // it off.
  #expect(!unknown.motionDetection)
  let odd = LiveActivityPreferences.decode(Data(#"{"motionDetection":"yes","autoStop":300}"#.utf8))
  #expect(!odd.motionDetection)
  #expect(odd.autoStop == .fiveMinutes)
  #expect(LiveActivityPreferences.decode(Data("not json".utf8)) == LiveActivityPreferences())
  #expect(LiveActivityPreferences.decode(Data("[]".utf8)) == LiveActivityPreferences())
}

/// Test builds of 1.1.0 saved a Shortcut Wait Time, which the Start shortcut's Wait Time option
/// replaced. The other choices saved beside it keep their meaning, and the data is marked to be
/// saved again without it.
@Test func liveActivityPreferencesSpotTheWithdrawnShortcutWaitTime() {
  let saved = Data(#"{"refreshRate":5,"autoStop":0,"shortcutWait":60}"#.utf8)
  let read = LiveActivityPreferences.decode(saved)
  #expect(read.updateFrequency == .everyFiveSeconds)
  #expect(read.autoStop == .never)
  #expect(LiveActivityPreferences.holdsWithdrawnKeys(saved))
  #expect(LiveActivityPreferences.holdsWithdrawnKeys(Data(#"{"shortcutWait":900}"#.utf8)))
  #expect(!LiveActivityPreferences.holdsWithdrawnKeys(Data(#"{"refreshRate":5}"#.utf8)))
  #expect(!LiveActivityPreferences.holdsWithdrawnKeys(nil))
  #expect(!LiveActivityPreferences.holdsWithdrawnKeys(Data("not json".utf8)))
  #expect(!LiveActivityPreferences.holdsWithdrawnKeys(Data("[]".utf8)))
}

@Test func liveActivityPreferencesReadAWithdrawnUpdateFrequencyAsTheDefault() {
  // Early test builds offered 30 seconds and saved it under the same key.
  let saved = LiveActivityPreferences.decode(Data(#"{"refreshRate":30,"autoStop":900}"#.utf8))
  #expect(saved.updateFrequency == .everySecond)
  #expect(saved.autoStop == .fifteenMinutes)
  // The choices still offered keep their meaning.
  let kept = LiveActivityPreferences.decode(Data(#"{"refreshRate":15,"autoStop":0}"#.utf8))
  #expect(kept.updateFrequency == .everyFifteenSeconds)
  #expect(kept.autoStop == .never)
}
