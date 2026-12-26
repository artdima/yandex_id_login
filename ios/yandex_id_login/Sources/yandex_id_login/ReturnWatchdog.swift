import Foundation

/// A scheduled action that can still be called off.
protocol ScheduledWork {
  func cancel()
}

/// Runs work after a delay. Replaced by a manual clock in tests.
protocol Scheduler {
  func schedule(after delay: TimeInterval, _ work: @escaping () -> Void) -> ScheduledWork
}

/// `Scheduler` on the main queue.
struct MainQueueScheduler: Scheduler {
  private final class Item: ScheduledWork {
    let workItem: DispatchWorkItem
    init(_ workItem: DispatchWorkItem) { self.workItem = workItem }
    func cancel() { workItem.cancel() }
  }

  func schedule(after delay: TimeInterval, _ work: @escaping () -> Void) -> ScheduledWork {
    let workItem = DispatchWorkItem(block: work)
    DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    return Item(workItem)
  }
}

/// Notices that the user came back from the Yandex app without finishing.
///
/// When sign-in goes through the Yandex app and the user simply switches
/// back, the SDK reports nothing and the request would wait forever. The
/// watchdog recognises that situation from app lifecycle events:
///
/// 1. the app goes to the background within `detectionWindow` of the start,
///    which means the Yandex app was opened;
/// 2. the app becomes active again with nothing presented on top of it;
/// 3. no sign-in callback URL arrives within `gracePeriod`.
///
/// Then `onTimeout` is called once. Sign-in in the browser never triggers
/// it: the browser is shown inside the app, so step 1 does not happen, and
/// if the user does leave during a web sign-in, the browser is still
/// presented on return (step 2).
final class ReturnWatchdog {
  struct Configuration: Equatable {
    /// How soon after the start the app must leave to count as "opened the Yandex app".
    var detectionWindow: TimeInterval = 3.0
    /// How long to wait for the callback URL after coming back.
    var gracePeriod: TimeInterval = 1.5
  }

  private enum State {
    case idle
    case watching(startedAt: TimeInterval)
    case away
    case returned(ScheduledWork)
    case finished
  }

  private let scheduler: Scheduler
  private let configuration: Configuration
  private let onTimeout: () -> Void
  private var state = State.idle

  init(
    scheduler: Scheduler,
    configuration: Configuration = Configuration(),
    onTimeout: @escaping () -> Void
  ) {
    self.scheduler = scheduler
    self.configuration = configuration
    self.onTimeout = onTimeout
  }

  /// Call right after the sign-in has been handed to the SDK.
  func start(now: TimeInterval) {
    guard case .idle = state else { return }
    state = .watching(startedAt: now)
  }

  func didEnterBackground(now: TimeInterval) {
    switch state {
    case .watching(let startedAt):
      // Leaving later than the window is the user's own doing, for example
      // fetching a code from SMS during a web sign-in: stand down for good.
      state = now - startedAt <= configuration.detectionWindow ? .away : .finished
    case .returned(let work):
      work.cancel()
      state = .away
    case .idle, .away, .finished:
      break
    }
  }

  func didBecomeActive(isPresentingModal: Bool) {
    guard case .away = state else { return }
    if isPresentingModal {
      // The sign-in UI is still on screen and will report its own result.
      state = .finished
      return
    }
    let work = scheduler.schedule(after: configuration.gracePeriod) { [weak self] in
      self?.timeOut()
    }
    state = .returned(work)
  }

  /// The sign-in callback URL has arrived: the SDK is finishing the sign-in.
  func callbackReceived() {
    stop()
  }

  /// The sign-in is over, whatever the outcome.
  func stop() {
    if case .returned(let work) = state {
      work.cancel()
    }
    state = .finished
  }

  private func timeOut() {
    guard case .returned = state else { return }
    state = .finished
    onTimeout()
  }
}
