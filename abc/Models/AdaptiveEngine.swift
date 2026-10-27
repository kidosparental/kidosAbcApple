//
//  AdaptiveEngine.swift
//  abc
//
//  Pure, deterministic exercise selection for Auto difficulty mode.
//  No SwiftData dependencies — operates on value-type snapshots with an
//  injected RNG so every policy rule is unit-testable.
//

import Foundation

/// A value-type copy of the fields the engine needs from a `QuizExercise`.
/// `index` is the exercise's position in the pool array handed to the engine,
/// so callers can map a decision back to the real model object.
struct ExerciseSnapshot {
    let index: Int
    let answer: String
    let type: ExerciseType
    let moduleOrder: Int
    let positionInModule: Int
    let correctAttempts: Int
    let incorrectAttempts: Int
    let consecutiveCorrect: Int
    let lastHintCount: Int
    let lastAttemptAt: Date?
    let lastCorrectAt: Date?

    /// Mastery fades after `AdaptiveEngine.masteryFadeAge` unattempted, so
    /// the progress bar reflects retention and old words come back as
    /// regular learning. A nil anchor (migrated data) keeps counters-only
    /// behavior. Keep in sync with `QuizExercise.isMastered(asOf:)`.
    func isMastered(asOf now: Date) -> Bool {
        guard consecutiveCorrect >= 2 && lastHintCount <= 1 else { return false }
        guard let anchor = lastCorrectAt ?? lastAttemptAt else { return true }
        return now.timeIntervalSince(anchor) <= AdaptiveEngine.masteryFadeAge
    }
}

/// What has happened so far this session. Maintained by the caller
/// (MainView) and read by the engine.
struct SessionSignals {
    /// Answers (lowercased) served this session, newest last. The engine
    /// won't re-serve anything in the trailing `repeatWindow` of this.
    var recentAnswers: [String] = []
    /// Whether each completed word this session was a struggle, newest last.
    var recentStruggles: [Bool] = []
    /// Exercise types served this session, newest last.
    var recentTypes: [ExerciseType] = []
    /// Words that were last completed as a struggle → how many other
    /// exercises have been served since (drives in-session spaced review).
    var servesSinceStruggle: [String: Int] = [:]

    /// Call when serving an exercise.
    mutating func recordServe(answer: String, type: ExerciseType) {
        recentAnswers.append(answer.lowercased())
        recentTypes.append(type)
        for key in servesSinceStruggle.keys where key != answer.lowercased() {
            servesSinceStruggle[key]? += 1
        }
    }

    /// Call when a word is completed.
    mutating func recordCompletion(answer: String, wasStruggle: Bool) {
        recentStruggles.append(wasStruggle)
        if wasStruggle {
            servesSinceStruggle[answer.lowercased()] = 0
        } else {
            servesSinceStruggle.removeValue(forKey: answer.lowercased())
        }
    }
}

enum AdaptiveEngine {

    /// Why the engine picked what it picked. The caller uses `.confidence`
    /// to clear the struggle streak; tests use it to assert policy.
    enum ServeReason {
        case confidence   // frustration guard: a word the child already owns
        case review       // spaced repetition of a struggled/stale word
        case frontier     // new learning at the right level
        case challenge    // everything mastered — hardest type, picture hidden
    }

    struct Decision {
        let index: Int
        let reason: ServeReason
    }

    // Tuning knobs.
    static let struggleWindow = 3          // look at the last N outcomes…
    static let struggleThreshold = 2       // …fire the guard at N struggles
    static let reviewChance = 0.3          // chance a due review jumps the queue
    static let reviewInterleave = 3        // serves before a word *counts* as due
    static let reviewStaleAge: TimeInterval = 24 * 60 * 60
    /// Mastery unattempted for this long no longer counts — the word drops
    /// out of the challenge pool and back into regular learning.
    static let masteryFadeAge: TimeInterval = 7 * 24 * 60 * 60
    static let defaultComfortableLength = 3
    /// A served word can't return until this many other serves have passed.
    /// Shrinks automatically when the pool is too small to honor it, so the
    /// effective gap for struggled-word review is max(this, reviewInterleave).
    static let repeatWindow = 5
    /// Frontier serves pick randomly among the next N eligible words so the
    /// curriculum order doesn't feel scripted.
    static let frontierWindow = 3

    /// Easiest-first ordering used when serving a confidence word.
    private static let typeEaseOrder: [ExerciseType] = [
        .audioToLetter, .wordToPicture, .dragAndDrop, .keyboard
    ]

    // MARK: - Signals

    /// The longest word the child has spelled cleanly (≤1 hint) in a
    /// hard-type exercise. New hard words unlock one letter past this.
    /// `floor` is the child-level high-water mark — a ratchet persisted
    /// outside the exercise stats so Start Over doesn't demote the child.
    static func comfortableWordLength(_ pool: [ExerciseSnapshot], floor: Int = 0) -> Int {
        let cleanHardLengths = pool
            .filter {
                ($0.type == .keyboard || $0.type == .dragAndDrop)
                    && $0.correctAttempts > 0 && $0.lastHintCount <= 1
            }
            .map { $0.answer.count }
        return max(cleanHardLengths.max() ?? defaultComfortableLength, floor)
    }

    static func isDueForReview(_ e: ExerciseSnapshot, signals: SessionSignals, now: Date) -> Bool {
        guard !e.isMastered(asOf: now), e.lastAttemptAt != nil else { return false }
        if let serves = signals.servesSinceStruggle[e.answer.lowercased()],
           serves >= reviewInterleave {
            return true
        }
        if let last = e.lastAttemptAt, now.timeIntervalSince(last) > reviewStaleAge {
            return true
        }
        return false
    }

    // MARK: - Selection

    static func nextExercise(
        from pool: [ExerciseSnapshot],
        signals: SessionSignals,
        now: Date,
        highWaterMark: Int = 0,
        rng: inout some RandomNumberGenerator
    ) -> Decision? {
        guard !pool.isEmpty else { return nil }

        // No-repeat rule: exclude the last `repeatWindow` served words,
        // shrinking the window until something is left to serve.
        var candidates: [ExerciseSnapshot] = pool
        for window in stride(from: repeatWindow, through: 0, by: -1) {
            let excluded = Set(signals.recentAnswers.suffix(window))
            let remaining = pool.filter { !excluded.contains($0.answer.lowercased()) }
            if !remaining.isEmpty {
                candidates = remaining
                break
            }
        }

        // 1. Frustration guard: after a rough patch, serve a word the child
        //    already owns so the session gets back on a win.
        let recentStruggleCount = signals.recentStruggles.suffix(struggleWindow).filter { $0 }.count
        if recentStruggleCount >= struggleThreshold {
            let mastered = candidates.filter { $0.isMastered(asOf: now) }
            if let pick = easiestConfidenceWord(from: mastered) {
                return Decision(index: pick.index, reason: .confidence)
            }
            // No mastered word to lean on — fall through to normal selection.
        }

        // 2. Spaced review: sometimes bring back a struggled or stale word.
        let due = candidates.filter { isDueForReview($0, signals: signals, now: now) }
        if !due.isEmpty, Double.random(in: 0..<1, using: &rng) < reviewChance {
            let oldest = due.min { ($0.lastAttemptAt ?? .distantPast) < ($1.lastAttemptAt ?? .distantPast) }!
            return Decision(index: oldest.index, reason: .review)
        }

        // 3. New-learning frontier.
        if let pick = frontierPick(
            from: candidates, fullPool: pool, signals: signals, now: now,
            highWaterMark: highWaterMark, rng: &rng
        ) {
            return Decision(index: pick.index, reason: .frontier)
        }

        // 5. Never a dead end: everything is mastered — challenge serves
        //    keep play going while getting harder, not repetitive: the
        //    least-recently-played word returns at its hardest exercise type
        //    (the caller hides the picture on typing serves).
        let families = Dictionary(grouping: candidates) { $0.answer.lowercased() }
        let oldestFamily = families.values.min { a, b in
            (a.compactMap { $0.lastAttemptAt }.max() ?? .distantPast)
                < (b.compactMap { $0.lastAttemptAt }.max() ?? .distantPast)
        }
        let hardest = oldestFamily?.max { a, b in
            (typeEaseOrder.firstIndex(of: a.type) ?? .max)
                < (typeEaseOrder.firstIndex(of: b.type) ?? .max)
        }
        return hardest.map { Decision(index: $0.index, reason: .challenge) }
    }

    /// Shortest, easiest-type mastered word — a guaranteed win.
    private static func easiestConfidenceWord(from mastered: [ExerciseSnapshot]) -> ExerciseSnapshot? {
        mastered.min { a, b in
            let aEase = typeEaseOrder.firstIndex(of: a.type) ?? typeEaseOrder.count
            let bEase = typeEaseOrder.firstIndex(of: b.type) ?? typeEaseOrder.count
            if a.answer.count != b.answer.count { return a.answer.count < b.answer.count }
            if aEase != bEase { return aEase < bEase }
            return (a.moduleOrder, a.positionInModule) < (b.moduleOrder, b.positionInModule)
        }
    }

    /// Unmastered exercises gated by the per-word ladder (easy → medium →
    /// hard siblings), the word-length ladder within hard, and a type-variety
    /// rule. Gates relax in reverse order rather than returning nothing.
    /// Serves a random pick from the next `frontierWindow` eligible words in
    /// curriculum order so sessions don't feel scripted.
    private static func frontierPick(
        from candidates: [ExerciseSnapshot],
        fullPool: [ExerciseSnapshot],
        signals: SessionSignals,
        now: Date,
        highWaterMark: Int,
        rng: inout some RandomNumberGenerator
    ) -> ExerciseSnapshot? {
        let unmastered = candidates.filter { !$0.isMastered(asOf: now) }
        guard !unmastered.isEmpty else { return nil }

        // Per-word ladder: a word's harder exercise waits until an easier
        // sibling of the same word has been answered correctly once.
        let siblings = Dictionary(grouping: fullPool, by: { $0.answer.lowercased() })
        func ladderAllows(_ e: ExerciseSnapshot) -> Bool {
            let family = siblings[e.answer.lowercased()] ?? []
            switch e.type {
            case .audioToLetter:
                return true
            case .wordToPicture:
                let easier = family.filter { $0.type == .audioToLetter }
                return easier.isEmpty || easier.contains { $0.correctAttempts > 0 }
            case .keyboard, .dragAndDrop:
                let easier = family.filter { $0.type == .audioToLetter || $0.type == .wordToPicture }
                return easier.isEmpty || easier.contains { $0.correctAttempts > 0 }
            }
        }

        // Word-length ladder: hard words unlock one letter past the longest
        // cleanly-solved word.
        let maxHardLength = comfortableWordLength(fullPool, floor: highWaterMark) + 1
        func lengthAllows(_ e: ExerciseSnapshot) -> Bool {
            guard e.type == .keyboard || e.type == .dragAndDrop else { return true }
            return e.answer.count <= maxHardLength
        }

        // Type variety: break up runs of 3 same-type serves when possible.
        let lastTypes = signals.recentTypes.suffix(3)
        let monotonousType: ExerciseType? =
            (lastTypes.count == 3 && Set(lastTypes).count == 1) ? lastTypes.first : nil
        func varietyAllows(_ e: ExerciseSnapshot) -> Bool {
            guard let monotonousType else { return true }
            return e.type != monotonousType
        }

        // Apply gates, relaxing from the least important when they empty the pool.
        let gateSets: [[(ExerciseSnapshot) -> Bool]] = [
            [ladderAllows, lengthAllows, varietyAllows],
            [ladderAllows, lengthAllows],
            [ladderAllows],
            []
        ]
        for gates in gateSets {
            let eligible = unmastered
                .filter { e in gates.allSatisfy { $0(e) } }
                .sorted {
                    ($0.moduleOrder, $0.positionInModule) < ($1.moduleOrder, $1.positionInModule)
                }
            if !eligible.isEmpty {
                return Array(eligible.prefix(frontierWindow)).randomElement(using: &rng)
            }
        }
        return nil
    }
}
