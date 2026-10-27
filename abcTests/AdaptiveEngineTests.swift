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

/// Deterministic RNG: the first draw is `value` (drives the review-chance
/// roll); each call then advances by a large odd constant so the rejection
/// sampling inside `randomElement(using:)` always terminates.
private struct FixedRandomNumberGenerator: RandomNumberGenerator {
    var value: UInt64
    mutating func next() -> UInt64 {
        defer { value = value &+ 0x9E3779B97F4A7C15 }
        return value
    }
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
    lastAttemptAt: Date? = nil,
    lastCorrectAt: Date? = nil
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
        lastAttemptAt: lastAttemptAt,
        lastCorrectAt: lastCorrectAt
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
        signals.recentAnswers = ["cat"]                  // cat was just played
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

        // cat's keyboard exercise is gated by its unsolved picture sibling —
        // the (randomized) frontier picks among the other eligible exercises.
        #expect(decision?.index != 0)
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
                     correct: 2, streak: 2, lastHints: 0)   // clean 5-letter solves (mastered)
        ]
        #expect(AdaptiveEngine.comfortableWordLength(pool) == 5)

        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)
        let decision = AdaptiveEngine.nextExercise(from: pool, signals: SessionSignals(), now: now, rng: &rng)

        // 6-letter planet is now within comfortable+1 — and the only
        // unmastered word, so it must be the frontier pick.
        #expect(decision?.index == 0)
    }

    // MARK: Child-level high-water mark

    @Test func highWaterMarkFloorsComfortableLength() {
        // No stats at all (fresh install or just-reset) — the mark wins
        // over the beginner default.
        #expect(AdaptiveEngine.comfortableWordLength([], floor: 6) == 6)
        // Stats above the mark win over the mark.
        let pool = [snapshot(index: 0, answer: "elephant", correct: 1, streak: 1)]
        #expect(AdaptiveEngine.comfortableWordLength(pool, floor: 6) == 8)
    }

    @Test func highWaterMarkKeepsLengthLadderAfterStatsReset() {
        // Fresh stats (as after Start Over), but the child-level mark
        // remembers clean 5-letter spelling: 6-letter "planet" is reachable
        // (5+1) while 8-letter "elephant" still is not.
        let pool = [
            snapshot(index: 0, answer: "planet", moduleOrder: 0, position: 0),
            snapshot(index: 1, answer: "elephant", moduleOrder: 0, position: 1)
        ]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(
            from: pool, signals: SessionSignals(), now: now,
            highWaterMark: 5, rng: &rng
        )

        #expect(decision?.reason == .frontier)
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

    // MARK: Rule 4 — no repeats within the window

    @Test func justPlayedWordIsSkipped() {
        var signals = SessionSignals()
        signals.recentAnswers = ["cat"]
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
        signals.recentAnswers = ["cat"]
        let pool = [snapshot(index: 0, answer: "cat")]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: signals, now: now, rng: &rng)

        #expect(decision?.index == 0)
    }

    @Test func wordsStayAwayForFiveServes() {
        // The 5 most recently served words are off the table; only the
        // last two pool entries are servable.
        var signals = SessionSignals()
        signals.recentAnswers = ["ant", "bee", "cow", "dog", "elk"]
        let pool = ["ant", "bee", "cow", "dog", "elk", "fox", "gnu"]
            .enumerated()
            .map { snapshot(index: $0.offset, answer: $0.element, position: $0.offset) }

        for value in [rollAboveReviewChance, rollBelowReviewChance, UInt64.max / 10] {
            var rng = FixedRandomNumberGenerator(value: value)
            let decision = AdaptiveEngine.nextExercise(from: pool, signals: signals, now: now, rng: &rng)
            #expect([5, 6].contains(decision?.index))
        }
    }

    @Test func repeatWindowRelaxesForTinyPools() {
        // Both words are recent — the window shrinks until the least
        // recently served word becomes eligible.
        var signals = SessionSignals()
        signals.recentAnswers = ["cat", "dog"]
        let pool = [
            snapshot(index: 0, answer: "cat", moduleOrder: 0, position: 0),
            snapshot(index: 1, answer: "dog", moduleOrder: 0, position: 1)
        ]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: signals, now: now, rng: &rng)

        #expect(decision?.index == 0)
    }

    // MARK: Rule 3 — randomized frontier

    @Test func frontierServesWithinNextThreeWords() {
        let pool = ["ant", "bee", "cow", "dog", "elk"]
            .enumerated()
            .map { snapshot(index: $0.offset, answer: $0.element, position: $0.offset) }

        for value in [rollAboveReviewChance, rollBelowReviewChance, UInt64.max / 10] {
            var rng = FixedRandomNumberGenerator(value: value)
            let decision = AdaptiveEngine.nextExercise(from: pool, signals: SessionSignals(), now: now, rng: &rng)
            #expect(decision?.reason == .frontier)
            #expect((decision?.index ?? .max) < AdaptiveEngine.frontierWindow)
        }
    }

    // MARK: Rule 5 — never a dead end (challenge serves)

    @Test func allMasteredPoolServesOldestWordAsChallenge() {
        let pool = [
            snapshot(index: 0, answer: "cat", correct: 3, streak: 3,
                     lastAttemptAt: now.addingTimeInterval(-100)),
            snapshot(index: 1, answer: "dog", correct: 3, streak: 3,
                     lastAttemptAt: now.addingTimeInterval(-5000))   // oldest
        ]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: SessionSignals(), now: now, rng: &rng)

        #expect(decision?.reason == .challenge)
        #expect(decision?.index == 1)
    }

    @Test func challengeServesHardestSiblingOfOldestWord() {
        // Both words fully mastered, each with a picture + spelling sibling.
        // "dog" was played longer ago, so its family is up — and within the
        // family the challenge picks the keyboard (hardest) exercise.
        let pool = [
            snapshot(index: 0, answer: "cat", type: .wordToPicture, position: 0,
                     correct: 3, streak: 3, lastAttemptAt: now.addingTimeInterval(-100)),
            snapshot(index: 1, answer: "cat", type: .keyboard, position: 1,
                     correct: 3, streak: 3, lastAttemptAt: now.addingTimeInterval(-100)),
            snapshot(index: 2, answer: "dog", type: .wordToPicture, position: 2,
                     correct: 3, streak: 3, lastAttemptAt: now.addingTimeInterval(-5000)),
            snapshot(index: 3, answer: "dog", type: .keyboard, position: 3,
                     correct: 3, streak: 3, lastAttemptAt: now.addingTimeInterval(-5000))
        ]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: SessionSignals(), now: now, rng: &rng)

        #expect(decision?.reason == .challenge)
        #expect(decision?.index == 3)
    }

    // MARK: Mastery fade

    @Test func masteryFadesAfterSevenDaysUnattempted() {
        let eightDaysAgo = now.addingTimeInterval(-8 * 24 * 60 * 60)
        let fresh = snapshot(index: 0, answer: "cat", correct: 3, streak: 3,
                             lastAttemptAt: now.addingTimeInterval(-600),
                             lastCorrectAt: now.addingTimeInterval(-600))
        let faded = snapshot(index: 1, answer: "dog", correct: 3, streak: 3,
                             lastAttemptAt: eightDaysAgo, lastCorrectAt: eightDaysAgo)

        #expect(fresh.isMastered(asOf: now))
        #expect(!faded.isMastered(asOf: now))
    }

    @Test func fadedWordLeavesChallengePoolAndIsServedAgain() {
        // "dog" was mastered 8 days ago — its mastery has faded, so instead
        // of a challenge serve it comes back as regular learning (review or
        // frontier), refreshing retention.
        let eightDaysAgo = now.addingTimeInterval(-8 * 24 * 60 * 60)
        let pool = [
            snapshot(index: 0, answer: "cat", correct: 3, streak: 3,
                     lastAttemptAt: now.addingTimeInterval(-600),
                     lastCorrectAt: now.addingTimeInterval(-600)),
            snapshot(index: 1, answer: "dog", correct: 3, streak: 3,
                     lastAttemptAt: eightDaysAgo, lastCorrectAt: eightDaysAgo)
        ]
        var rng = FixedRandomNumberGenerator(value: rollAboveReviewChance)

        let decision = AdaptiveEngine.nextExercise(from: pool, signals: SessionSignals(), now: now, rng: &rng)

        #expect(decision?.index == 1)
        #expect(decision?.reason == .frontier)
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
