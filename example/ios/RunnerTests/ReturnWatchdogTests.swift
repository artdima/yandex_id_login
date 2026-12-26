import XCTest

@testable import yandex_id_login

/// `Scheduler` whose time only moves when a test says so.
final class ManualScheduler: Scheduler {
  private final class Item: ScheduledWork {
    let delay: TimeInterval
    let work: () -> Void
    var isCancelled = false
    var hasFired = false

    init(delay: TimeInterval, work: @escaping () -> Void) {
      self.delay = delay
      self.work = work
    }

    func cancel() { isCancelled = true }
  }

  private var items: [Item] = []

  var scheduledDelays: [TimeInterval] { items.map(\.delay) }
  var pendingCount: Int { items.filter { !$0.isCancelled && !$0.hasFired }.count }

  func schedule(after delay: TimeInterval, _ work: @escaping () -> Void) -> ScheduledWork {
    let item = Item(delay: delay, work: work)
    items.append(item)
    return item
  }

  /// Lets every scheduled delay elapse.
  func fireAll() {
    for item in items where !item.isCancelled && !item.hasFired {
      item.hasFired = true
      item.work()
    }
  }
}

final class ReturnWatchdogTests: XCTestCase {

  private var scheduler: ManualScheduler!
  private var timeouts = 0
  private var watchdog: ReturnWatchdog!

  override func setUp() {
    super.setUp()
    scheduler = ManualScheduler()
    timeouts = 0
    watchdog = ReturnWatchdog(
      scheduler: scheduler,
      configuration: .init(detectionWindow: 3, gracePeriod: 1.5),
      onTimeout: { [unowned self] in self.timeouts += 1 })
  }

  /// Start, leave for the Yandex app right away and come back with nothing on screen.
  private func leaveAndReturn() {
    watchdog.start(now: 100)
    watchdog.didEnterBackground(now: 100.6)
    watchdog.didBecomeActive(isPresentingModal: false)
  }

  func testFiresOnceWhenTheUserReturnsFromTheYandexAppWithoutACallback() {
    leaveAndReturn()
    XCTAssertEqual(timeouts, 0, "must wait for the grace period")
    XCTAssertEqual(scheduler.scheduledDelays, [1.5])

    scheduler.fireAll()

    XCTAssertEqual(timeouts, 1)
  }

  func testDoesNotFireWhenTheCallbackArrivesInTime() {
    leaveAndReturn()

    watchdog.callbackReceived()
    scheduler.fireAll()

    XCTAssertEqual(timeouts, 0)
    XCTAssertEqual(scheduler.pendingCount, 0)
  }

  func testDoesNotFireWhenTheCallbackArrivesBeforeTheAppIsActive() {
    watchdog.start(now: 100)
    watchdog.didEnterBackground(now: 100.6)

    watchdog.callbackReceived()
    watchdog.didBecomeActive(isPresentingModal: false)
    scheduler.fireAll()

    XCTAssertEqual(timeouts, 0)
    XCTAssertTrue(scheduler.scheduledDelays.isEmpty)
  }

  func testDoesNotFireWhenTheAppNeverLeft() {
    watchdog.start(now: 100)

    // A system alert or the in-app browser only deactivates the app.
    watchdog.didBecomeActive(isPresentingModal: false)
    watchdog.didBecomeActive(isPresentingModal: true)
    scheduler.fireAll()

    XCTAssertEqual(timeouts, 0)
    XCTAssertTrue(scheduler.scheduledDelays.isEmpty)
  }

  func testDoesNotFireWhenTheUserLeftLaterThanTheDetectionWindow() {
    watchdog.start(now: 100)

    watchdog.didEnterBackground(now: 103.1)
    watchdog.didBecomeActive(isPresentingModal: false)
    scheduler.fireAll()

    XCTAssertEqual(timeouts, 0)
    XCTAssertTrue(scheduler.scheduledDelays.isEmpty)
  }

  func testLeavingExactlyAtTheEndOfTheWindowStillCounts() {
    watchdog.start(now: 100)

    watchdog.didEnterBackground(now: 103)
    watchdog.didBecomeActive(isPresentingModal: false)
    scheduler.fireAll()

    XCTAssertEqual(timeouts, 1)
  }

  func testDoesNotFireWhenSignInUIIsStillPresentedOnReturn() {
    watchdog.start(now: 100)
    watchdog.didEnterBackground(now: 100.6)

    watchdog.didBecomeActive(isPresentingModal: true)
    scheduler.fireAll()
    // Standing down is final, even if the UI is gone on a later return.
    watchdog.didEnterBackground(now: 110)
    watchdog.didBecomeActive(isPresentingModal: false)
    scheduler.fireAll()

    XCTAssertEqual(timeouts, 0)
    XCTAssertTrue(scheduler.scheduledDelays.isEmpty)
  }

  func testStopCancelsTheGraceTimer() {
    leaveAndReturn()

    watchdog.stop()
    scheduler.fireAll()

    XCTAssertEqual(timeouts, 0)
    XCTAssertEqual(scheduler.pendingCount, 0)
  }

  func testLeavingAgainDuringTheGracePeriodRestartsItOnTheNextReturn() {
    leaveAndReturn()

    watchdog.didEnterBackground(now: 101)
    XCTAssertEqual(scheduler.pendingCount, 0, "the first timer must be cancelled")
    scheduler.fireAll()
    XCTAssertEqual(timeouts, 0)

    watchdog.didBecomeActive(isPresentingModal: false)
    XCTAssertEqual(scheduler.scheduledDelays, [1.5, 1.5])
    scheduler.fireAll()

    XCTAssertEqual(timeouts, 1)
  }

  func testNothingHappensAfterItHasFired() {
    leaveAndReturn()
    scheduler.fireAll()

    watchdog.start(now: 200)
    watchdog.didEnterBackground(now: 200.5)
    watchdog.didBecomeActive(isPresentingModal: false)
    scheduler.fireAll()

    XCTAssertEqual(timeouts, 1)
    XCTAssertEqual(scheduler.scheduledDelays, [1.5])
  }

  func testNothingHappensBeforeStart() {
    watchdog.didEnterBackground(now: 100)
    watchdog.didBecomeActive(isPresentingModal: false)
    scheduler.fireAll()

    XCTAssertEqual(timeouts, 0)
    XCTAssertTrue(scheduler.scheduledDelays.isEmpty)
  }

  func testDefaultTimings() {
    XCTAssertEqual(
      ReturnWatchdog.Configuration(), .init(detectionWindow: 3.0, gracePeriod: 1.5))
  }
}
