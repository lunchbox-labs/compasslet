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
  /// Whether asking waits for `answerPrompt()`, as while the system's prompt shows.
  var holdsPrompt = false
  private var prompt: CheckedContinuation<Void, Never>?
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
    guard authorization == .notDetermined else { return }
    if holdsPrompt { await withCheckedContinuation { prompt = $0 } }
    authorization = answer
  }

  /// Answers a prompt that `holdsPrompt` kept showing.
  func answerPrompt() {
    prompt?.resume()
    prompt = nil
  }

  /// Whether a held prompt is showing.
  var isPromptShowing: Bool { prompt != nil }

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
