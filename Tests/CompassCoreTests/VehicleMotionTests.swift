import CompassCore
import Foundation
import Testing

struct VehicleMotionTests {
  private let time = Date(timeIntervalSince1970: 100)
  private let later = Date(timeIntervalSince1970: 160)

  private let driving = MotionActivityReading(automotive: true)
  private let stoppedAtALight = MotionActivityReading(stationary: true, automotive: true)
  private let standing = MotionActivityReading(stationary: true)
  private let walking = MotionActivityReading(walking: true)

  @Test func aVehicleShowsWhetherItMovesOrHasStopped() {
    for start in [VehicleMotion.unknown, .inVehicle, .onFoot(since: time)] {
      #expect(start.after(driving, now: later) == .inVehicle)
      #expect(start.after(stoppedAtALight, now: later) == .inVehicle)
    }
  }

  @Test func movingOnFootAfterAVehicleIsLeavingIt() {
    let onFoot = [
      walking, MotionActivityReading(running: true), MotionActivityReading(cycling: true),
    ]
    for activity in onFoot {
      #expect(VehicleMotion.inVehicle.after(activity, now: later) == .onFoot(since: later))
    }
  }

  @Test func walkingBeforeAnyVehicleHasShownIsNotLeavingOne() {
    #expect(VehicleMotion.unknown.after(walking, now: later) == .unknown)
  }

  @Test func beingOnFootKeepsItsStartThroughMoreWalkingAndStanding() {
    let onFoot = VehicleMotion.onFoot(since: time)
    #expect(onFoot.after(walking, now: later) == onFoot)
    #expect(onFoot.after(standing, now: later) == onFoot)
  }

  @Test func standingStillOrNoActivityChangesNothing() {
    for start in [VehicleMotion.unknown, .inVehicle, .onFoot(since: time)] {
      #expect(start.after(standing, now: later) == start)
      #expect(start.after(MotionActivityReading(), now: later) == start)
    }
  }

  @Test func aReadingWithoutConfidenceChangesNothing() {
    let unsureWalking = MotionActivityReading(walking: true, isConfident: false)
    let unsureDriving = MotionActivityReading(automotive: true, isConfident: false)
    #expect(VehicleMotion.inVehicle.after(unsureWalking, now: later) == .inVehicle)
    #expect(VehicleMotion.unknown.after(unsureDriving, now: later) == .unknown)
    let onFoot = VehicleMotion.onFoot(since: time)
    #expect(onFoot.after(unsureDriving, now: later) == onFoot)
  }

  @Test func aVehicleAndWalkingTogetherIsAVehicle() {
    let both = MotionActivityReading(walking: true, automotive: true)
    #expect(VehicleMotion.onFoot(since: time).after(both, now: later) == .inVehicle)
  }
}
