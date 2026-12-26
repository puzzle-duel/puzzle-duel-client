import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/advertising/wombo_ad_ledger.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_feedback.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx_scope.dart';
import 'package:puzzle_duel_mobile/presentation/game/offer_tray.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Playable Wombo Combo. Board and score come only from core-001.wombo.v1.
final class WomboComboFlow extends StatefulWidget {
  const WomboComboFlow({
    super.key,
    required this.controller,
    this.seed,
    this.profile =
        const String.fromEnvironment('PZD_APP_ENV') == 'staging'
        ? WomboPlayableCandidate.uatProfile
        : WomboPlayableCandidate.defaultProfile,
  });

  final TournamentController controller;
  final int? seed;
  final WomboGeneratorProfile profile;

  @override
  State<WomboComboFlow> createState() => _WomboComboFlowState();
}

final class _WomboComboFlowState extends State<WomboComboFlow> {
  late WomboPlayState _play;
  late int _seed;
  late String _completionId;
  List<List<Piece?>>? _presentationCells;
  final List<Move> _moves = [];
  int? _selected;
  bool _resolving = false;
  bool _finished = false;
  String? _comboBanner;
  Set<String> _clearing = {};
  int _generation = 0;
  int? _adBoundary;

  @override
  void initState() {
    super.initState();
    _seed = widget.seed ?? Random().nextInt(1 << 31);
    try {
      _play = startWomboPlay(_seed, profile: widget.profile);
    } on StateError {
      _seed = 42;
      _play = startWomboPlay(_seed, profile: widget.profile);
    }
    _completionId = _newCompletionId();
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: 'wombo_combo',
        ),
      ),
    );
  }

  String _newCompletionId() =>
      'wombo-$_seed-${DateTime.now().microsecondsSinceEpoch}-'
      '${Random.secure().nextInt(1 << 32).toRadixString(16)}';

  Future<void> _place(int row, int column) async {
    if (_resolving || _finished || _selected == null) return;
    final move = Move(
      offerIndex: _selected!,
      tap: Coordinate(row: row, column: column),
    );
    final applied = applyWomboPlayMove(_play, move);
    switch (applied) {
      case WomboPlayMoveRejected():
        widget.controller.haptics.rejected();
        GameSfxScope.maybeOf(context)?.play(GameSfxEvent.reject);
        widget.controller.presentAppFeedback(
          kind: AppFeedbackKind.warning,
          message: TournamentCopy.of(context).pick(
            'That cell cannot take this piece.',
            'Bu hücre bu taşı alamaz.',
          ),
        );
        return;
      case WomboPlayMoveUnsafe():
        widget.controller.haptics.rejected();
        widget.controller.presentAppFeedback(
          kind: AppFeedbackKind.warning,
          message: TournamentCopy.of(context).pick(
            'The board could not resolve that move.',
            'Tahta bu hamleyi çözemedi.',
          ),
        );
        return;
      case WomboPlayMoveApplied():
        await _present(applied, move);
    }
  }

  Future<void> _present(WomboPlayMoveApplied applied, Move move) async {
    final generation = ++_generation;
    final placed = [for (final row in _play.board.cells) List<Piece?>.of(row)];
    final landing = applied.core.landing;
    placed[landing.row][landing.column] =
        _play.board.offers[move.offerIndex].pieceOrNull;
    setState(() {
      _presentationCells = placed;
      _resolving = true;
      _selected = null;
    });
    widget.controller.haptics.accepted();
    final sfx = GameSfxScope.maybeOf(context);
    sfx?.play(GameSfxEvent.place);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    for (final wave in applied.core.waves) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _clearing = {
          for (final cell in wave.clearedCells) '${cell.row},${cell.column}',
        };
        _comboBanner = wave.matchedGroups.any((group) => group.groupSize >= 6)
            ? TournamentCopy.of(context).pick(
                'Large group +${wave.scoreDelta}',
                'Büyük grup +${wave.scoreDelta}',
              )
            : '+${wave.scoreDelta}';
      });
      sfx?.play(sfxForClearWave(wave.waveIndex));
      widget.controller.haptics.cleared();
      if (!reduceMotion) {
        await Future<void>.delayed(const Duration(milliseconds: 220));
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _clearing = {};
        _presentationCells = wave.boardAfterClear;
      });
      if (wave.movedPieces.isNotEmpty && !reduceMotion) {
        await Future<void>.delayed(const Duration(milliseconds: 160));
      }
      if (!mounted || generation != _generation) return;
      setState(() => _presentationCells = wave.boardAfterShift);
    }
    if (!mounted || generation != _generation) return;
    if (applied.core.waveCount > 0) {
      sfx?.play(GameSfxEvent.chainComplete);
    }
    _moves.add(move);
    final ended = applied.play.board.status == GameStatus.ended;
    setState(() {
      _play = applied.play;
      _presentationCells = null;
      _resolving = ended;
      _comboBanner = applied.comboLevel == 'Normal' ? null : applied.comboLevel;
    });
    if (ended) {
      widget.controller.haptics.completed();
      sfx?.play(GameSfxEvent.roundEnd);
      await _recordCompletion();
      if (!mounted || generation != _generation) return;
      unawaited(_submitReplay());
      setState(() {
        _resolving = false;
        _finished = true;
      });
    }
  }

  Future<void> _recordCompletion() async {
    try {
      final ledger = WomboAdLedger(
        DirectoryKvStore(widget.controller.stateDirectory),
      );
      final completed = await ledger.recordCompletion(_completionId);
      _adBoundary = WomboAdLedger.boundaryForCompleted(completed);
    } catch (_) {
      _adBoundary = null;
    }
  }

  Future<void> _submitReplay() async {
    try {
      await widget.controller.api.post('/v1/wombo/replay', {
        'completionId': _completionId,
        'seed': _seed,
        'rulesetId': kWomboRulesetId,
        'rulesetVersion': kWomboRulesetVersion,
        'generatorId': kWomboGeneratorId,
        'profileId': widget.profile.id,
        'moves': [for (final move in _moves) move.toJson()],
        'claimedScore': _play.board.score,
        'claimedBonusMoves': _play.bonusMovesGranted,
      });
    } catch (_) {
      // Offline and guest play stay local. XP waits for a later verified submit.
    }
  }

  Future<void> _leave() async {
    if (_resolving) return;
    final manager = widget.controller.ads;
    if (!_finished || manager == null) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    await manager.continueAfterWomboResult(
      ledger: WomboAdLedger(DirectoryKvStore(widget.controller.stateDirectory)),
      boundary: _adBoundary,
      stillCurrent: () => mounted,
      action: () {
        if (mounted) Navigator.of(context).pop();
      },
    );
  }

  Future<void> _restart() async {
    if (!_finished || _resolving) return;
    final manager = widget.controller.ads;
    if (manager == null) {
      _startAgain();
      return;
    }
    await manager.continueAfterWomboResult(
      ledger: WomboAdLedger(DirectoryKvStore(widget.controller.stateDirectory)),
      boundary: _adBoundary,
      stillCurrent: () => mounted && _finished,
      action: _startAgain,
    );
  }

  void _startAgain() {
    if (!mounted) return;
    setState(() {
      _play = startWomboPlay(_seed, profile: widget.profile);
      _completionId = _newCompletionId();
      _adBoundary = null;
      _presentationCells = null;
      _moves.clear();
      _selected = null;
      _resolving = false;
      _finished = false;
      _comboBanner = null;
      _clearing = {};
      _generation += 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: ArcadeBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              _Hud(
                copy: copy,
                score: _play.board.score,
                moves: _play.movesRemaining,
                combo: _comboBanner,
                onClose: _leave,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: _WomboBoard(
                    play: _play,
                    cells: _presentationCells ?? _play.board.cells,
                    clearing: _clearing,
                    enabled: !_resolving && !_finished,
                    onTap: _place,
                  ),
                ),
              ),
              if (_finished)
                _ResultBar(
                  copy: copy,
                  score: _play.board.score,
                  bonus: _play.bonusMovesGranted,
                  bestWave: _play.bestWaveCount,
                  onAgain: _restart,
                  onHome: _leave,
                )
              else
                OfferTray(
                  offers: _play.board.offers,
                  selectedIndex: _selected,
                  enabled: !_resolving,
                  onSelect: (index) {
                    widget.controller.haptics.selection();
                    setState(() => _selected = index);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _Hud extends StatelessWidget {
  const _Hud({
    required this.copy,
    required this.score,
    required this.moves,
    required this.combo,
    required this.onClose,
  });

  final TournamentCopy copy;
  final int score;
  final int moves;
  final String? combo;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        children: [
          IconButton(
            key: const Key('wombo-close'),
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded),
            color: GameTokens.textPrimary,
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  copy.pick('Wombo Combo', 'Wombo Combo'),
                  style: const TextStyle(
                    color: GameTokens.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
                Text(
                  copy.pick(
                    'Score $score  ·  Moves $moves',
                    'Skor $score  ·  Hamle $moves',
                  ),
                  key: const Key('wombo-hud'),
                  style: const TextStyle(color: GameTokens.textSecondary),
                ),
                if (combo != null)
                  Text(
                    combo!,
                    key: const Key('wombo-combo-level'),
                    style: const TextStyle(
                      color: GameTokens.scoreGlow,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

final class _WomboBoard extends StatelessWidget {
  const _WomboBoard({
    required this.play,
    required this.cells,
    required this.clearing,
    required this.enabled,
    required this.onTap,
  });

  final WomboPlayState play;
  final List<List<Piece?>> cells;
  final Set<String> clearing;
  final bool enabled;
  final void Function(int row, int column) onTap;

  @override
  Widget build(BuildContext context) {
    final blocked = {
      for (final cell in play.board.blocked) '${cell.row},${cell.column}',
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = min(constraints.maxWidth, constraints.maxHeight);
        final cell = side / 8;
        return Center(
          child: SizedBox(
            key: const Key('wombo-board'),
            width: side,
            height: side,
            child: Column(
              children: [
                for (var row = 0; row < 8; row++)
                  Expanded(
                    child: Row(
                      children: [
                        for (var column = 0; column < 8; column++)
                          Expanded(
                            child: _Cell(
                              key: Key('wombo-cell-$row-$column'),
                              size: cell,
                              piece: cells[row][column],
                              blocked: blocked.contains('$row,$column'),
                              clearing: clearing.contains('$row,$column'),
                              enabled: enabled,
                              onTap: () => onTap(row, column),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

final class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.size,
    required this.piece,
    required this.blocked,
    required this.clearing,
    required this.enabled,
    required this.onTap,
  });

  final double size;
  final Piece? piece;
  final bool blocked;
  final bool clearing;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: enabled && piece == null && !blocked,
      label: blocked
          ? 'Blocked cell'
          : piece == null
          ? 'Empty cell'
          : '${piece!.shape.wire} ${piece!.direction.wire}',
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: clearing ? 0.15 : 1,
          child: Container(
            margin: const EdgeInsets.all(1),
            decoration: BoxDecoration(
              color: blocked
                  ? GameTokens.border
                  : GameTokens.surface.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: GameTokens.border),
            ),
            child: piece == null
                ? null
                : Center(
                    child: PieceGlyph(piece: piece!, size: size * 0.72),
                  ),
          ),
        ),
      ),
    );
  }
}

final class _ResultBar extends StatelessWidget {
  const _ResultBar({
    required this.copy,
    required this.score,
    required this.bonus,
    required this.bestWave,
    required this.onAgain,
    required this.onHome,
  });

  final TournamentCopy copy;
  final int score;
  final int bonus;
  final int bestWave;
  final VoidCallback onAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: [
          Text(
            copy.pick('Wombo complete', 'Wombo tamamlandı'),
            key: const Key('wombo-result'),
            style: const TextStyle(
              color: GameTokens.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            copy.pick(
              'Score $score · Best wave $bestWave · Bonus moves $bonus',
              'Skor $score · En iyi dalga $bestWave · Bonus hamle $bonus',
            ),
            style: const TextStyle(color: GameTokens.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const Key('wombo-again'),
                  onPressed: onAgain,
                  child: Text(copy.pick('Play again', 'Yeniden oyna')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  key: const Key('wombo-home'),
                  onPressed: onHome,
                  child: Text(copy.pick('Home', 'Ana sayfa')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
