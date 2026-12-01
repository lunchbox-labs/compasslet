import Foundation

/// What the phone's motion says its owner is doing, as Core Motion's activity reports it, without
/// Core Motion. The kinds aren't exclusive: a car stopped at a light is `automotive` and
/// `stationary`.
public struct MotionActivityReading: Sendable, Equatable {
  /// How sure the system is of the reading.
  public enum Confidence: Sendable, Equatable { case low, medium, high }

  public var stationary: Bool
  public var walking: Bool
  public var running: Bool
  public var cycling: Bool
  public var automotive: Bool
  public var confidence: Confidence

  public init(
    stationary: Bool = false, walking: Bool = false, running: Bool = false, cycling: Bool = false,
    automotive: Bool = false, confidence: Confidence = .high
  ) {
    self.stationary = stationary
    self.walking = walking
    self.running = running
    self.cycling = cycling
    self.automotive = automotive
    self.confidence = confidence
  }
}

/// Where motion activity puts the phone relative to a vehicle during a drive.
public enum VehicleMotion: Sendable, Equatable {
  /// Motion hasn't shown a vehicle yet, or isn't being read.
  case unknown
  /// In a vehicle. `moving` is whether the latest sign of it was the vehicle moving, and not a
  /// stop, as at a traffic light or once parked.
  case inVehicle(moving: Bool)
  /// On foot after having been in a vehicle, since this time: its owner left the vehicle.
  case onFoot(since: Date)

  public var isInVehicle: Bool {
    if case .inVehicle = self { return true }
    return false
  }

  /// The motion after a new reading at `now`.
  ///
  /// A reading with low confidence changes nothing. A vehicle shows with medium confidence. Leaving
  /// it takes walking or running with high confidence, because a wrong reading of that would end a
  /// drive early; cycling never counts, since Core Motion can report it from a slow car. Walking
  /// before any vehicle has shown changes nothing either: someone walking to the car hasn't left
  /// it. Standing still, or walking the system is less sure of, stops a vehicle from counting as
  /// moving, and ends neither being in it nor being on foot.
  public func after(_ activity: MotionActivityReading, now: Date) -> VehicleMotion {
    guard activity.confidence != .low else { return self }
    if activity.automotive { return .inVehicle(moving: !activity.stationary) }
    guard isInVehicle else { return self }
    if activity.walking || activity.running {
      return activity.confidence == .high ? .onFoot(since: now) : .inVehicle(moving: false)
    }
    return activity.stationary ? .inVehicle(moving: false) : self
  }
}
