import Foundation

/// What the phone's motion says its owner is doing, as Core Motion's activity reports it, without
/// Core Motion. The kinds aren't exclusive: a car stopped at a light is `automotive` and
/// `stationary`.
public struct MotionActivityReading: Sendable, Equatable {
  public var stationary: Bool
  public var walking: Bool
  public var running: Bool
  public var cycling: Bool
  public var automotive: Bool
  /// Whether the system gives the reading medium or high confidence.
  public var isConfident: Bool

  public init(
    stationary: Bool = false, walking: Bool = false, running: Bool = false, cycling: Bool = false,
    automotive: Bool = false, isConfident: Bool = true
  ) {
    self.stationary = stationary
    self.walking = walking
    self.running = running
    self.cycling = cycling
    self.automotive = automotive
    self.isConfident = isConfident
  }
}

/// Where motion activity puts the phone relative to a vehicle during a drive.
public enum VehicleMotion: Sendable, Equatable {
  /// Motion hasn't shown a vehicle yet, or isn't being read.
  case unknown
  /// In a vehicle, moving or stopped, as at a traffic light or once parked.
  case inVehicle
  /// On foot, or cycling, after having been in a vehicle, since this time: its owner left the
  /// vehicle.
  case onFoot(since: Date)

  /// The motion after a new reading at `now`. A reading without medium or high confidence, or one
  /// that names no vehicle and no movement on foot, such as standing still, changes nothing, so a
  /// stop doesn't end being in a vehicle and standing doesn't end being on foot. Walking before
  /// any vehicle has shown changes nothing either, since someone walking to the car hasn't left
  /// it.
  public func after(_ activity: MotionActivityReading, now: Date) -> VehicleMotion {
    guard activity.isConfident else { return self }
    if activity.automotive { return .inVehicle }
    guard activity.walking || activity.running || activity.cycling, self == .inVehicle else {
      return self
    }
    return .onFoot(since: now)
  }
}
