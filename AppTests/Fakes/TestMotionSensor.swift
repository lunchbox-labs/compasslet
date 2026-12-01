import CompassCore
@testable import Compass

/// Motion activity whose access a test sets and whose readings a test sends, recording what the
/// drive asks of it.
@MainActor
final class TestMotionSensor: MotionActivitySensor {
  var isAvailable: Bool
  var authorization: MotionAuthorization
  var receive: ((MotionActivityReading) -> Void)?
  /// What access becomes when it is asked for while undecided.
  var answer = MotionAuthorization.authorized
  var requests = 0
  var starts = 0
  var stops = 0
  /// Whether the drive is reading motion: started and not stopped since.
  var isRunning = false

  init(authorization: MotionAuthorization = .authorized, isAvailable: Bool = true) {
    self.authorization = authorization
    self.isAvailable = isAvailable
  }

  func requestAuthorization() async {
    requests += 1
    if authorization == .notDetermined { authorization = answer }
  }

  func start() {
    starts += 1
    isRunning = true
  }

  func stop() {
    stops += 1
    isRunning = false
  }

  /// Sends a reading as Core Motion would, only while the drive reads motion.
  func send(_ activity: MotionActivityReading) {
    guard isRunning else { return }
    receive?(activity)
  }
}
