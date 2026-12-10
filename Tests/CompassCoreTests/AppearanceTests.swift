import CompassCore
import Foundation
import Testing

@Test func eachSurfaceKeepsItsOwnValuesAndResetsAlone() {
  var preferences = AppearancePreferences()
  #expect(preferences.values(for: .phone) == AppearanceValues())
  #expect(preferences.values(for: .activity) == AppearanceValues())
  var phone = preferences.values(for: .phone)
  phone.rotation = .arrow
  phone.showDegrees = false
  preferences.setValues(phone, for: .phone)
  #expect(preferences.values(for: .phone) == phone)
  #expect(preferences.values(for: .activity) == AppearanceValues())
  var activity = preferences.values(for: .activity)
  activity.lastUpdated = .elapsed
  preferences.setValues(activity, for: .activity)
  preferences.theme = .dark
  preferences.reset(.phone)
  #expect(preferences.values(for: .phone) == AppearanceValues())
  #expect(preferences.values(for: .activity) == activity)
  #expect(preferences.theme == .dark)
  preferences.reset(.activity)
  #expect(preferences.values(for: .activity) == AppearanceValues())
}

@Test func thePhoneCanHideItsReadoutButTheActivityKeepsAReading() {
  var preferences = AppearancePreferences()
  var hidden = AppearanceValues()
  hidden.showDirection = false
  hidden.showDegrees = false
  preferences.setValues(hidden, for: .phone)
  #expect(!preferences.values(for: .phone).hasReadout)
  preferences.setValues(hidden, for: .activity)
  #expect(preferences.values(for: .activity) == hidden.requiringReadout())
  #expect(preferences.values(for: .activity).showDirection)
  #expect(!preferences.values(for: .activity).showDegrees)
}

@Test func surfacesSavedFollowingSharedValuesKeepTheirLook() throws {
  // Earlier versions saved shared values under "global", and a surface's own values only once
  // it stopped following them.
  let shared = Data(#"{"global":{"showDegrees":false,"minorTicks":8},"theme":"dark"}"#.utf8)
  let following = AppearancePreferences.decode(shared)
  for surface in AppearanceSurface.allCases {
    #expect(!following.values(for: surface).showDegrees)
    #expect(following.values(for: surface).minorTicks == .eight)
  }
  #expect(following.theme == .dark)
  let mixed = Data(
    #"{"global":{"showDegrees":false,"labels":"outside"},"phone":{"rotation":"arrow"}}"#.utf8)
  let preferences = AppearancePreferences.decode(mixed)
  #expect(preferences.values(for: .phone).rotation == .arrow)
  #expect(preferences.values(for: .phone).showDegrees)
  #expect(preferences.values(for: .phone).cardinalLabels == .inside)
  #expect(!preferences.values(for: .activity).showDegrees)
  #expect(preferences.values(for: .activity).cardinalLabels == .outside)
  // Shared values with the readout hidden showed a direction on every surface that followed them.
  let hidden = AppearancePreferences.decode(
    Data(#"{"global":{"showDirection":false,"showDegrees":false}}"#.utf8))
  for surface in AppearanceSurface.allCases {
    #expect(hidden.values(for: surface).showDirection)
    #expect(!hidden.values(for: surface).showDegrees)
  }
  // A phone that had hidden its own readout keeps it hidden.
  let hiddenPhone = AppearancePreferences.decode(
    Data(#"{"global":{},"phone":{"showDirection":false,"showDegrees":false}}"#.utf8))
  #expect(!hiddenPhone.values(for: .phone).hasReadout)
  #expect(hiddenPhone.values(for: .activity) == AppearanceValues())
  // Once saved again, the shared values are gone and each surface holds what it showed.
  let saved = try JSONEncoder().encode(preferences)
  let keys = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
  #expect(keys["global"] == nil)
  #expect(AppearancePreferences.decode(saved) == preferences)
}

@Test func appearanceRoundTripAndMalformedStorageRecovery() throws {
  var preferences = AppearancePreferences()
  var custom = preferences.values(for: .phone)
  custom.cardinalLabels = .hidden
  custom.minorTicks = .eight
  preferences.setValues(custom, for: .phone)
  let data = try JSONEncoder().encode(preferences)
  #expect(AppearancePreferences.decode(data) == preferences)
  #expect(AppearancePreferences.decode(Data("bad json".utf8)) == AppearancePreferences())
  #expect(AppearancePreferences.decode(nil) == AppearancePreferences())
  // Keep a structurally valid stored document so normalization, not decoder fallback, is tested.
  var stored = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
  var hidden = try #require(stored["activity"] as? [String: Any])
  hidden["showDirection"] = false
  hidden["showDegrees"] = false
  hidden["minorTicks"] = MinorTicks.eight.rawValue
  stored["activity"] = hidden
  let normalized = AppearancePreferences.decode(try JSONSerialization.data(withJSONObject: stored))
  #expect(normalized.values(for: .activity).hasReadout)
  #expect(normalized.values(for: .activity).minorTicks == .eight)
  #expect(normalized.values(for: .phone) == custom)
}

@Test func tickChoicesDivideEveryQuadrantWithoutDuplicatedEndpoints() {
  for choice in MinorTicks.allCases {
    let angles = choice.angles
    #expect(angles.count == 4 * (choice.rawValue + 1))
    #expect(Set(angles).count == angles.count)
    #expect(angles.filter { $0.truncatingRemainder(dividingBy: 90) == 0 } == [0, 90, 180, 270])
    #expect(angles.allSatisfy { (0..<360).contains($0) })
  }
}

@Test func readoutSizesExtendToAccessibilityCategoriesWithStableStorage() throws {
  // The accessibility categories follow the standard ones in order, and the boundary between
  // them is the largest standard category.
  let sizes = ReadoutTextSize.allCases
  #expect(sizes.map(\.rawValue) == sizes.map(\.rawValue).sorted())
  #expect(sizes.first == .xSmall)
  #expect(sizes.last == .accessibility5)
  let accessibilitySizes = sizes.drop(while: { !$0.isAccessibilitySize })
  #expect(accessibilitySizes.allSatisfy { $0.isAccessibilitySize })
  #expect(accessibilitySizes.first == .accessibility1)
  #expect(!ReadoutTextSize.xxxLarge.isAccessibilitySize)
  #expect(ReadoutTextSize.accessibility1.isAccessibilitySize)
  // A size saved before the accessibility categories existed keeps its meaning. The stored
  // value 6 is the historical wire value for Extra Extra Extra Large, written here
  // independently of the current encoder so a shift in raw values would be caught.
  var preferences = AppearancePreferences()
  var phone = preferences.values(for: .phone)
  phone.useSystemTextSize = false
  preferences.setValues(phone, for: .phone)
  var stored = try #require(
    JSONSerialization.jsonObject(with: JSONEncoder().encode(preferences)) as? [String: Any])
  var earlier = try #require(stored["phone"] as? [String: Any])
  earlier["customTextSize"] = 6
  stored["phone"] = earlier
  let legacy = AppearancePreferences.decode(try JSONSerialization.data(withJSONObject: stored))
  #expect(legacy.values(for: .phone).customTextSize == .xxxLarge)
  #expect(!legacy.values(for: .phone).useSystemTextSize)
  // The largest accessibility size has its own stable stored value.
  earlier["customTextSize"] = 11
  stored["phone"] = earlier
  let largest = AppearancePreferences.decode(try JSONSerialization.data(withJSONObject: stored))
  #expect(largest.values(for: .phone).customTextSize == .accessibility5)
  phone.customTextSize = .accessibility5
  preferences.setValues(phone, for: .phone)
  #expect(AppearancePreferences.decode(try JSONEncoder().encode(preferences)) == preferences)
}

@Test func reducedMotionChoiceDefaultsForAppearancesSavedWithoutIt() throws {
  // A document saved before the field existed decodes with the standard choice and keeps
  // every other stored value.
  var preferences = AppearancePreferences()
  var phone = preferences.values(for: .phone)
  phone.showDegrees = false
  phone.minorTicks = .eight
  phone.cardinalLabels = .outside
  phone.rotation = .arrow
  preferences.setValues(phone, for: .phone)
  var stored = try #require(
    JSONSerialization.jsonObject(with: JSONEncoder().encode(preferences)) as? [String: Any])
  var earlier = try #require(stored["phone"] as? [String: Any])
  #expect(earlier.removeValue(forKey: "reducedMotionDial") != nil)
  stored["phone"] = earlier
  let decoded = AppearancePreferences.decode(try JSONSerialization.data(withJSONObject: stored))
  #expect(decoded.values(for: .phone).reducedMotionDial == .steadyReadout)
  #expect(decoded == preferences)
  // Any key an earlier version did not store falls back to the standard choice.
  stored["phone"] = [String: Any]()
  let sparse = AppearancePreferences.decode(try JSONSerialization.data(withJSONObject: stored))
  #expect(sparse == AppearancePreferences())
  phone.reducedMotionDial = .rotatingDial
  preferences.setValues(phone, for: .phone)
  let restored = AppearancePreferences.decode(try JSONEncoder().encode(preferences))
  #expect(restored.values(for: .phone).reducedMotionDial == .rotatingDial)
  #expect(restored == preferences)
}

@Test func readoutSizeChoiceIsKeptPerSurface() throws {
  var preferences = AppearancePreferences()
  var phone = preferences.values(for: .phone)
  phone.useSystemTextSize = false
  phone.customTextSize = .xxxLarge
  preferences.setValues(phone, for: .phone)
  #expect(preferences.values(for: .activity).useSystemTextSize)
  #expect(!preferences.values(for: .phone).useSystemTextSize)
  #expect(preferences.values(for: .phone).customTextSize == .xxxLarge)
  let restored = AppearancePreferences.decode(try JSONEncoder().encode(preferences))
  #expect(restored == preferences)
}

@Test func retiredWidgetPreferencesDoNotResetOtherSurfacesOrRemainInSettings() throws {
  var preferences = AppearancePreferences()
  var phone = preferences.values(for: .phone)
  phone.rotation = .arrow
  preferences.setValues(phone, for: .phone)
  var activity = preferences.values(for: .activity)
  activity.showDegrees = false
  preferences.setValues(activity, for: .activity)
  let encoded = try JSONEncoder().encode(preferences)
  var legacy = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
  legacy["widget"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(phone))
  let decoded = AppearancePreferences.decode(try JSONSerialization.data(withJSONObject: legacy))
  #expect(decoded.values(for: .phone) == phone)
  #expect(decoded.values(for: .activity) == activity)
  #expect(!AppearanceSurface.allCases.contains { $0.rawValue == "widget" })
  let saved = try #require(
    JSONSerialization.jsonObject(with: JSONEncoder().encode(decoded)) as? [String: Any])
  #expect(saved["widget"] == nil)
}

@Test func appThemeDefaultsToSystemWithoutResettingSavedAppearances() throws {
  #expect(AppearancePreferences().theme == .system)
  let legacy = Data(
    #"{"global":{"showDegrees":false},"phone":{"rotation":"arrow"},"activity":{"labels":"outside"}}"#
      .utf8)
  let decoded = AppearancePreferences.decode(legacy)
  #expect(decoded.theme == .system)
  #expect(decoded.values(for: .phone).showDegrees)
  #expect(decoded.values(for: .phone).rotation == .arrow)
  #expect(decoded.values(for: .activity).cardinalLabels == .outside)
  var stored = try #require(JSONSerialization.jsonObject(with: legacy) as? [String: Any])
  stored["theme"] = "unsupported-future-theme"
  let unknown = AppearancePreferences.decode(try JSONSerialization.data(withJSONObject: stored))
  #expect(unknown == decoded)
}

@Test func appThemeRoundTripsIndependentlyOfSurfaceValues() throws {
  for theme in AppTheme.allCases {
    var preferences = AppearancePreferences()
    var phone = preferences.values(for: .phone)
    phone.rotation = .arrow
    preferences.setValues(phone, for: .phone)
    let activity = preferences.values(for: .activity)
    preferences.theme = theme
    let restored = AppearancePreferences.decode(try JSONEncoder().encode(preferences))
    #expect(restored.theme == theme)
    #expect(restored.values(for: .phone) == phone)
    #expect(restored.values(for: .activity) == activity)
  }
}

@Test func phonePresentationOnlyHidesDialForSteadyReadingWithReduceMotion() {
  for reduceMotion in [false, true] {
    for mode in ReducedMotionDial.allCases {
      for direction in [false, true] {
        for degrees in [false, true] {
          var appearance = AppearanceValues()
          appearance.reducedMotionDial = mode
          appearance.showDirection = direction
          appearance.showDegrees = degrees
          appearance.minorTicks = .five
          appearance.cardinalLabels = .outside
          appearance.rotation = .arrow
          let state = PhoneCompassPresentation(appearance: appearance, reduceMotion: reduceMotion)
          let steady = reduceMotion && mode == .steadyReadout
          #expect(state.showsDial == !steady)
          #expect(state.appearance.showDirection == (direction || (steady && !degrees)))
          #expect(state.appearance.showDegrees == degrees)
          #expect(state.appearance.minorTicks == .five)
          #expect(state.appearance.cardinalLabels == .outside)
          #expect(state.appearance.rotation == .arrow)
          #expect(appearance.showDirection == direction)
        }
      }
    }
  }
}

@Test func readoutModesMapVisibleFieldsAndPreserveOtherAppearanceChoices() {
  for mode in ReadoutMode.allCases {
    var value = AppearanceValues()
    value.rotation = .arrow
    value.cardinalLabels = .hidden
    value.setReadoutMode(mode)
    #expect(value.readoutMode == mode)
    #expect(value.showDirection == (mode != .degrees))
    #expect(value.showDegrees == (mode != .direction))
    #expect(value.rotation == .arrow)
    #expect(value.cardinalLabels == .hidden)
  }
  var hidden = AppearanceValues()
  hidden.showDirection = false
  hidden.showDegrees = false
  #expect(hidden.readoutMode == nil)
  #expect(!hidden.hasReadout)
}

@Test func legacyActivityTimestampsDefaultToTimeWithoutLosingAppearance() throws {
  let data = Data(
    #"{"global":{"showDegrees":false},"activity":{"customTextSize":5,"useSystemTextSize":false}}"#
      .utf8)
  let preferences = AppearancePreferences.decode(data)
  let activity = preferences.values(for: .activity)
  #expect(activity.lastUpdated == .time)
  #expect(activity.shortReadout == .degrees)
  #expect(activity.customTextSize == .xxLarge)
  #expect(!activity.useSystemTextSize)
  #expect(activity.showDegrees)
  #expect(!preferences.values(for: .phone).showDegrees)
}

@Test func lastUpdatedChoicePersistsForTheActivityAlone() throws {
  var preferences = AppearancePreferences()
  var activity = preferences.values(for: .activity)
  activity.lastUpdated = .elapsed
  preferences.setValues(activity, for: .activity)
  let restored = AppearancePreferences.decode(try JSONEncoder().encode(preferences))
  #expect(restored.values(for: .activity).lastUpdated == .elapsed)
  #expect(restored.values(for: .phone).lastUpdated == .time)
}

@Test func separateLockScreenAndCarPlayChoicesBecomeTheLockScreenChoice() throws {
  // Earlier versions saved one choice for the Lock Screen and one for CarPlay.
  let data = Data(
    #"{"activity":{"lockScreenTimestamp":"hidden","smallActivityTimestamp":"elapsed"}}"#.utf8)
  let preferences = AppearancePreferences.decode(data)
  #expect(preferences.values(for: .activity).lastUpdated == .hidden)
  let carPlayOnly = AppearancePreferences.decode(
    Data(#"{"activity":{"smallActivityTimestamp":"elapsed"}}"#.utf8))
  #expect(carPlayOnly.values(for: .activity).lastUpdated == .time)
  let saved = try JSONEncoder().encode(preferences.values(for: .activity))
  let keys = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
  #expect(keys["lockScreenTimestamp"] as? String == "hidden")
  #expect(keys["smallActivityTimestamp"] == nil)
}

@Test func shortReadoutChoicePersistsPerSurface() throws {
  var preferences = AppearancePreferences()
  var activity = preferences.values(for: .activity)
  activity.shortReadout = .direction
  preferences.setValues(activity, for: .activity)
  let restored = AppearancePreferences.decode(try JSONEncoder().encode(preferences))
  #expect(restored.values(for: .activity).shortReadout == .direction)
  #expect(restored.values(for: .phone).shortReadout == .degrees)
}

@Test func renamedFieldsKeepTheirStoredKeys() throws {
  let data = Data(#"{"activity":{"labels":"hidden","lockScreenTimestamp":"elapsed"}}"#.utf8)
  let preferences = AppearancePreferences.decode(data)
  let activity = preferences.values(for: .activity)
  #expect(activity.cardinalLabels == .hidden)
  #expect(activity.lastUpdated == .elapsed)
  let encoded = try JSONEncoder().encode(activity)
  let keys = try JSONSerialization.jsonObject(with: encoded) as? [String: Any]
  #expect(keys?["labels"] as? String == "hidden")
  #expect(keys?["lockScreenTimestamp"] as? String == "elapsed")
}
