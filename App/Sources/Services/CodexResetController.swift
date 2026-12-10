import OSLog
import Combine
import Foundation
import HeadroomCore
import SwiftUI

@MainActor
final class CodexResetController: ObservableObject {
    @Published private(set) var ticketAnimationSerial: UInt64 = 0
    @Published private(set) var ticketDissolveInFlight = false
    @Published private(set) var ticketRefillInFlight = false
    @Published private(set) var ticketRefillStarted = false
    var ticketHidden: Bool { ticketRefillInFlight || (ticketDissolveInFlight && !ticketRefillStarted) }
    private var ticketDissolveTimeout: DispatchWorkItem?
    private var ticketRefillTimeout: DispatchWorkItem?
    func startTicketRefill(serial: UInt64) {
        guard serial == ticketAnimationSerial, ticketDissolveInFlight,
              !ticketRefillStarted else { return }
        // The page retains the same card at zero. Animate that presentation too;
        // this is only a visual handoff and never changes the account balance.
        // Keep the static face hidden while the incoming layer takes over.
        ticketRefillInFlight = true
        ticketRefillStarted = true
        let timeout = DispatchWorkItem { [weak self] in self?.finishTicketRefill(serial: serial) }
        ticketRefillTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: timeout)
    }
    func finishTicketDissolve(serial: UInt64, animateRefill: Bool = true) {
        guard serial == ticketAnimationSerial, ticketDissolveInFlight else { return }
        ticketDissolveTimeout?.cancel()
        ticketDissolveTimeout = nil
        // Fallback for a renderer that could not deliver the early handoff.
        // A completed overlapping refill must never start a second time.
        if animateRefill { startTicketRefill(serial: serial) }
        else { finishTicketRefill(serial: serial) }
        ticketDissolveInFlight = false
    }
    func finishTicketRefill(serial: UInt64) {
        guard serial == ticketAnimationSerial else { return }
        ticketRefillTimeout?.cancel()
        ticketRefillTimeout = nil
        ticketRefillInFlight = false
    }
    private func cancelTicketAnimations() {
        ticketDissolveTimeout?.cancel(); ticketDissolveTimeout = nil
        ticketRefillTimeout?.cancel(); ticketRefillTimeout = nil
        ticketDissolveInFlight = false
        ticketRefillInFlight = false
        ticketRefillStarted = false
    }
    enum Phase: Equatable {
        case idle, preparing, confirming(CodexResetPreparation), submitting
        case finished(CodexResetOutcome), failed(CodexResetError)
    }
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var usageDisabled = false
    private var preferenceObservation: AnyCancellable?
    private let makeCoordinator: () -> CodexRateLimitResetCoordinator
    private let refresh: () async -> Void
    private let journalURL: URL
    private var coordinator: CodexRateLimitResetCoordinator?
    private var revision: UInt64 = 0
    var hasPendingAttempt: Bool { FileManager.default.fileExists(atPath: journalURL.path) }
    var busy: Bool { phase == .preparing || phase == .submitting || ticketDissolveInFlight || ticketRefillInFlight }

    static var defaultJournalURL: URL {
        let folder = "Headroom"
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(folder).appendingPathComponent("codex-reset-journal.json")
    }

    init(journalURL: URL, makeCoordinator: @escaping () -> CodexRateLimitResetCoordinator,
         refresh: @escaping () async -> Void, preferences: AppPreferences? = nil) {
        self.journalURL = journalURL
        self.makeCoordinator = makeCoordinator
        self.refresh = refresh
        preferenceObservation = preferences?.$resetCreditUsageDisabled.removeDuplicates().sink { [weak self] disabled in
            self?.usageDisabled = disabled
            if disabled { self?.cancelConfirmation() }
        }
    }

    func prepare() async {
        guard !usageDisabled, !busy else { return }
        revision &+= 1
        let generation = revision
        AppLogger.reset.info("Preparing reset confirmation")
        phase = .preparing
        let service = makeCoordinator()
        coordinator = service
        do {
            let confirmation = try await service.prepare()
            guard generation == revision, !usageDisabled else { return }
            phase = .confirming(confirmation)
        } catch {
            guard generation == revision else { return }
            phase = .failed(error as? CodexResetError ?? .connectionFailed)
        }
    }

    func cancelConfirmation() {
        guard phase != .submitting else { return }
        cancelTicketAnimations()
        revision &+= 1
        coordinator = nil
        phase = .idle
    }

    func confirm() async {
        guard !usageDisabled, case .confirming(let preparation) = phase, let coordinator else { return }
        let generation = revision
        AppLogger.reset.info("Submitting confirmed reset")
        phase = .submitting
        let result: Phase
        do { result = .finished(try await coordinator.execute(preparation)) }
        catch { result = .failed(error as? CodexResetError ?? .outcomeUnknown) }
        // Server truth drives all surfaces. Never synthesize 100% or decrement
        // credits locally, including after an ambiguous response.
        await refresh()
        phase = result
        // Animate only a newly confirmed success, after server data refresh.
        // Unknown outcomes/retries must never imply another card was consumed.
        if generation == revision, phase == .finished(.reset), !usageDisabled {
            beginTicketDissolve()
        }
    }
    private func beginTicketDissolve() {
        ticketAnimationSerial &+= 1
        ticketRefillStarted = false
        ticketDissolveInFlight = true
        let serial = ticketAnimationSerial
        let timeout = DispatchWorkItem { [weak self] in self?.finishTicketDissolve(serial: serial) }
        ticketDissolveTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: timeout)
    }
}

