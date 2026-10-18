//
//  AdaptiveEngineTests.swift
//  abcTests
//
//  One test per Auto-mode selection policy rule. The engine is pure
//  (snapshots in, decision out, injected RNG), so these run without SwiftData.
//

import Testing
import Foundation
@testable import abc

/// Deterministic RNG so review-chance rolls are reproducible.
private struct FixedRandomNumberGenerator: RandomNumberGenerator {
    var value: UInt64
    mutating func next() -> UInt64 { value }
}

private func snapshot(
    index: Int,
    answer: String,
    type: ExerciseType = .keyboard,
    moduleOrder: Int = 0,
    position: Int = 0,
    correct: Int = 0,
    incorrect: Int = 0,
    streak: Int = 0,
    lastHints: Int = 0,
    lastAttemptAt: Date? = nil
) -> ExerciseSnapshot {
    ExerciseSnapshot(
        index: index,
        answer: answer,
        type: type,
        moduleOrder: moduleOrder,
        positionInModule: position,
        correctAttempts: correct,
        incorrectAttempts: incorrect,
        consecutiveCorrect: streak,
        lastHintCount: lastHints,
        lastAttemptAt: lastAttemptAt
    )
}

/// RNG value that makes the 30% review roll FAIL (Double.random → ~1.0).
private let rollAboveReviewChance = UInt64.max / 2
/// RNG value that makes the 30% review roll SUCCEED (Double.random → 0.0).
private let rollBelowReviewChance: UInt64 = 0

struct AdaptiveEngineTests {

    let now = Date(timeIntervalSince1970: 1_700_000_000)

    // MARK: Rule 1 — frustration guard

    @Test func frustrationGuardServesMasteredShortWord() {
        let pool = [
            snapshot(index: 0, answer: "elephant", moduleOrder: 0, position: 0),              // frontier word
            snapshot(index: 1, answer: "cat", type: .audioToLetter, correct: 3, streak: 3),   // mastered, easy, short
            snapshot(index: 2, answer: "banana", correct: 3, streak: 3)                       // mastered, longer
        ]
        var signals = SessionSignals()
        signals.recentStruggles = [true, true, false]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: signals, now: now, rng: &rng)

        #expect(decision?.reason == .confidence)
        #expect(decision?.index == 1)
    }

    @Test func noStrugglesMeansNoConfidenceServe() {
        let pool = [
            snapshot(index: 0, answer: "sun"),
            snapshot(index: 1, answer: "cat", correct: 3, streak: 3)
        ]
        var signals = SessionSignals()
        signals.recentStruggles = [false, true, false]   // only 1 of last 3
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: signals, now: now, rng: &rng)

        #expect(decision?.reason == .frontier)
        #expect(decision?.index == 0)
    }

    // MARK: Rule 2 — spaced review

    @Test func struggledWordReturnsAfterInterleave() {
        var signals = SessionSignals()
        signals.servesSinceStruggle["cat"] = 3           // 3 other serves since the struggle
        let pool = [
            snapshot(index: 0, answer: "cat", correct: 1, streak: 0, lastHints: 3,
                     lastAttemptAt: now.addingTimeInterval(-600)),
            snapshot(index: 1, answer: "dog", position: 1)
        ]
        var rng = FixedRandomNumberGenerator(value: rollBelowReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: signals, now: now, rng: &rng)

        #expect(decision?.reason == .review)
        #expect(decision?.index == 0)
    }

    @Test func reviewWaitsForInterleaveCount() {
        var signals = SessionSignals()
        signals.servesSinceStruggle["cat"] = 1           // too soon
        signals.lastServedAnswer = "cat"                 // cat was just played
        let pool = [
            snapshot(index: 0, answer: "cat", correct: 1, streak: 0, lastHints: 3,
                     lastAttemptAt: now.addingTimeInterval(-600)),
            snapshot(index: 1, answer: "dog", position: 1)
        ]
        var rng = FixedRandomNumberGenerator(value: rollBelowReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: signals, now: now, rng: &rng)

        #expect(decision?.reason == .frontier)
        #expect(decision?.index == 1)
    }

    // MARK: Rule 3 — per-word ladder

    @Test func hardLockedUntilEasierSiblingSolved() {
        let pool = [
            snapshot(index: 0, answer: "cat", type: .keyboard, moduleOrder: 0, position: 0),
            snapshot(index: 1, answer: "cat", type: .wordToPicture, moduleOrder: 0, position: 1),
            snapshot(index: 2, answer: "dog", type: .keyboard, moduleOrder: 0, position: 2)
        ]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: SessionSignals(), now: now, rng: &rng)

        // cat's keyboard exercise is gated by its unsolved picture sibling;
        // the picture exercise itself is the frontier.
        #expect(decision?.index == 1)
    }

    @Test func hardUnlocksAfterSiblingCorrect() {
        let pool = [
            snapshot(index: 0, answer: "cat", type: .keyboard, moduleOrder: 0, position: 0),
            snapshot(index: 1, answer: "cat", type: .wordToPicture, moduleOrder: 0, position: 1,
                     correct: 2, streak: 2)
        ]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: SessionSignals(), now: now, rng: &rng)

        #expect(decision?.index == 0)
    }

    // MARK: Rule 3 — word-length ladder

    @Test func longHardWordsWaitForComfortableLength() {
        // Nothing solved yet → comfortable length defaults to 3, so 4-letter
        // words are reachable (3+1) but the 6-letter word is not.
        let pool = [
            snapshot(index: 0, answer: "planet", moduleOrder: 0, position: 0),
            snapshot(index: 1, answer: "frog", moduleOrder: 0, position: 1)
        ]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: SessionSignals(), now: now, rng: &rng)

        #expect(decision?.index == 1)
    }

    @Test func cleanSolveRaisesComfortableLength() {
        let pool = [
            snapshot(index: 0, answer: "planet", moduleOrder: 0, position: 0),
            snapshot(index: 1, answer: "frogs", moduleOrder: 0, position: 1,
                     correct: 1, streak: 1, lastHints: 0)   // clean 5-letter solve
        ]
        #expect(AdaptiveEngine.comfortableWordLength(pool) == 5)

        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)
        let decision = AdaptiveEngine.nextExercise(from: pool, signals: SessionSignals(), now: now, rng: &rng)

        // 6-letter planet is now within comfortable+1.
        #expect(decision?.index == 0)
    }

    // MARK: Rule 3 — type variety

    @Test func varietyBreaksRunsOfThreeSameType() {
        var signals = SessionSignals()
        signals.recentTypes = [.keyboard, .keyboard, .keyboard]
        let pool = [
            snapshot(index: 0, answer: "cat", type: .keyboard, moduleOrder: 0, position: 0),
            snapshot(index: 1, answer: "dog", type: .audioToLetter, moduleOrder: 0, position: 1)
        ]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: signals, now: now, rng: &rng)

        #expect(decision?.index == 1)
    }

    // MARK: Rule 4 — no immediate repeat

    @Test func justPlayedWordIsSkipped() {
        var signals = SessionSignals()
        signals.lastServedAnswer = "cat"
        let pool = [
            snapshot(index: 0, answer: "cat", moduleOrder: 0, position: 0),
            snapshot(index: 1, answer: "dog", moduleOrder: 0, position: 1)
        ]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: signals, now: now, rng: &rng)

        #expect(decision?.index == 1)
    }

    @Test func repeatAllowedWhenOnlyWordLeft() {
        var signals = SessionSignals()
        signals.lastServedAnswer = "cat"
        let pool = [snapshot(index: 0, answer: "cat")]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: signals, now: now, rng: &rng)

        #expect(decision?.index == 0)
    }

    // MARK: Rule 5 — never a dead end

    @Test func allMasteredPoolStillServesOldestAsRecycle() {
        let pool = [
            snapshot(index: 0, answer: "cat", correct: 3, streak: 3,
                     lastAttemptAt: now.addingTimeInterval(-100)),
            snapshot(index: 1, answer: "dog", correct: 3, streak: 3,
                     lastAttemptAt: now.addingTimeInterval(-5000))   // oldest
        ]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: SessionSignals(), now: now, rng: &rng)

        #expect(decision?.reason == .recycle)
        #expect(decision?.index == 1)
    }

    @Test func emptyPoolReturnsNil() {
        var rng = FixedRandomNumberGenerator(value: 0)
        #expect(AdaptiveEngine.nextExercise(from: [], signals: SessionSignals(), now: now, rng: &rng) == nil)
    }

    // MARK: Signals bookkeeping

    @Test func signalsTrackServesSinceStruggle() {
        var signals = SessionSignals()
        signals.recordCompletion(answer: "cat", wasStruggle: true)
        signals.recordServe(answer: "dog", type: .keyboard)
        signals.recordServe(answer: "sun", type: .keyboard)
        #expect(signals.servesSinceStruggle["cat"] == 2)

        signals.recordCompletion(answer: "cat", wasStruggle: false)
        #expect(signals.servesSinceStruggle["cat"] == nil)
    }

    // MARK: TypingAssistConfig regression

    @Test func earnedPointsHalvesPerHintWithFloor() {
        #expect(TypingAssistConfig.earnedPoints(base: 50, hints: 0) == 50)
        #expect(TypingAssistConfig.earnedPoints(base: 50, hints: 1) == 25)
        #expect(TypingAssistConfig.earnedPoints(base: 50, hints: 3) == 6)
        #expect(TypingAssistConfig.earnedPoints(base: 50, hints: Int.bitWidth) == TypingAssistConfig.minEarnedPoints)
    }
}
