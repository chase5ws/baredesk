import Foundation
import Testing
@testable import ProperBarCore

private let start = Date(timeIntervalSince1970: 1000)

@Test func aLaunchingAppJumpsAndLandsEachPeriod() {
    var bounces = Bounces()
    bounces.begin("chess", at: start)
    #expect(bounces.height("chess", at: start) == 0)
    #expect(abs(bounces.height("chess", at: start + Bounces.period / 2) - 1) < 0.001)
    #expect(bounces.height("chess", at: start + Bounces.period * 1.5) > 0.99)
    #expect(bounces.height("notes", at: start + Bounces.period / 2) == 0)
}

@Test func finishingLetsTheCurrentJumpLandThenStops() {
    var bounces = Bounces()
    bounces.begin("chess", at: start)
    bounces.end("chess", at: start + Bounces.period * 1.4)
    #expect(bounces.isBouncing("chess", at: start + Bounces.period * 1.9))
    #expect(!bounces.isBouncing("chess", at: start + Bounces.period * 2.01))
    #expect(bounces.height("chess", at: start + Bounces.period * 2.5) == 0)
}

@Test func anInstantLaunchStillJumpsOnce() {
    var bounces = Bounces()
    bounces.begin("chess", at: start)
    bounces.end("chess", at: start)
    #expect(bounces.isBouncing("chess", at: start + Bounces.period / 2))
    #expect(!bounces.isBouncing("chess", at: start + Bounces.period * 1.01))
}

@Test func anAppThatNeverReportsReadyStopsAtTheLimit() {
    var bounces = Bounces()
    bounces.begin("stuck", at: start)
    bounces.begin("stuck", at: start + 10)
    #expect(bounces.isBouncing("stuck", at: start + Bounces.limit - 0.1))
    #expect(!bounces.isBouncing("stuck", at: start + Bounces.limit))
    bounces.prune(at: start + Bounces.limit)
    #expect(bounces.ids.isEmpty)
    #expect(bounces.nextStop == nil)
}

@Test func anAppCanJumpAgainOnItsNextLaunch() {
    var bounces = Bounces()
    bounces.begin("chess", at: start)
    bounces.end("chess", at: start)
    bounces.begin("chess", at: start + 60)
    #expect(bounces.isBouncing("chess", at: start + 60.3))
}

@Test func aClickOnARunningAppHopsOnceAndLower() {
    var bounces = Bounces()
    bounces.hop("notes", at: start)
    let top = bounces.height("notes", at: start + Bounces.hopPeriod / 2)
    #expect(abs(top - Bounces.hopPeak) < 0.001 && top < 1)
    #expect(!bounces.isBouncing("notes", at: start + Bounces.hopPeriod * 1.01))
    #expect(bounces.nextStop == start + Bounces.hopPeriod)
}

@Test func clickingAgainInTheAirDoesNotRestartTheHop() {
    var bounces = Bounces()
    bounces.hop("notes", at: start)
    let once = bounces
    bounces.hop("notes", at: start + 0.2)
    #expect(bounces == once)
    bounces.begin("chess", at: start)
    bounces.hop("chess", at: start + 0.1)
    #expect(bounces.height("chess", at: start + Bounces.period / 2) > 0.99)
}

@Test func aLaunchDuringAHopWaitsForTheLanding() {
    var bounces = Bounces()
    bounces.hop("notes", at: start)
    bounces.begin("notes", at: start + 0.2)
    #expect(bounces.height("notes", at: start + Bounces.hopPeriod) < 0.001)
    #expect(bounces.height("notes", at: start + Bounces.hopPeriod + Bounces.period / 2) > 0.99)
    #expect(bounces.isBouncing("notes", at: start + 5))
}
