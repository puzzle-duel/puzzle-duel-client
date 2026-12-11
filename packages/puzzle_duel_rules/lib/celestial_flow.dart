/// Candidate-only Celestial Flow API. No legacy rules are replaced.
library;

export 'puzzle_duel_rules.dart'
    show
        CelestialRowSource,
        CelestialFlowState,
        CelestialFlowStep,
        CelestialFlowResult,
        advanceCelestialFlow,
        generateCelestialFlowRow,
        CelestialCell,
        CelestialPracticeState,
        CelestialPracticeMove,
        CelestialSeamWave,
        startCelestialPractice,
        applyCelestialPracticeMove,
        kCelestialPracticeRules,
        kCelestialPracticeGenerator,
        kCelestialQueueDepth;
