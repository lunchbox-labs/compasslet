import CompassCore

/// Whether Compasslet may read the phone's motion activity.
enum MotionAuthorization { case notDetermined, authorized, denied, restricted }

/// The phone's motion activity, which a drive reads to tell driving from a stop or from walking
/// away.
@MainActor
protocol MotionActivitySensor: AnyObject {
  /// Whether this iPhone reports motion activity at all.
  var isAvailable: Bool { get }
  var authorization: MotionAuthorization { get }
  var receive: ((MotionActivityReading) -> Void)? { get set }
  /// Asks for Motion & Fitness access while it is undecided, and returns once it has an answer.
  /// iOS shows its prompt only to an app in the foreground.
  func requestAuthorization() async
  func start()
  func stop()
}
