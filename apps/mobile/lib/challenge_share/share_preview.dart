import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/challenge_share/share_card_data.dart';
import 'package:puzzle_duel_mobile/challenge_share/share_copy.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

const _nativeShare = MethodChannel('pzd/challenge_share');

void _shareLog(String operation, {bool failed = false}) {
  unawaited(DiagnosticRuntime.logger.log(LogEvent(
    level: failed ? LogLevel.warning : LogLevel.info,
    code: failed ? LogCode.diagnosticFailure : LogCode.screenOpened,
    operation: operation,
  )));
}

/// One app-wide preview at a time, including rapid taps and route transitions.
bool _previewOpen = false;

void openSharePreview(
  BuildContext context, {
  required TournamentController controller,
  required int expectedEpoch,
  required TournamentCopy copy,
  RecordShareData? record,
  TournamentShareData? tournament,
}) {
  if (_previewOpen || controller.accountStateEpoch != expectedEpoch ||
      (record == null) == (tournament == null)) {
    return;
  }
  _previewOpen = true;
  _shareLog('share_preview_opened');
  unawaited(Navigator.of(context).push<void>(MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'challenge_share_preview'),
    builder: (_) => SharePreview(
      controller: controller, expectedEpoch: expectedEpoch, copy: copy,
      record: record, tournament: tournament,
    ),
  )).whenComplete(() => _previewOpen = false));
}

final class SharePreview extends StatefulWidget {
  const SharePreview({
    super.key, required this.controller, required this.expectedEpoch,
    required this.copy, this.record, this.tournament,
  });

  final TournamentController controller;
  final int expectedEpoch;
  final TournamentCopy copy;
  final RecordShareData? record;
  final TournamentShareData? tournament;

  @override
  State<SharePreview> createState() => _SharePreviewState();
}

final class _SharePreviewState extends State<SharePreview> {
  final _capture = GlobalKey();
  ShareExportFormat _format = ShareExportFormat.story;
  bool _busy = false;
  bool _failed = false;
  bool _invalidated = false;

  bool get _valid => mounted && !_invalidated &&
      widget.controller.accountStateEpoch == widget.expectedEpoch;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_accountChanged);
  }

  void _accountChanged() {
    if (mounted && widget.controller.accountStateEpoch != widget.expectedEpoch &&
        !_invalidated) {
      setState(() => _invalidated = true);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_accountChanged);
    super.dispose();
  }

  Future<void> _share() async {
    if (!_valid || _busy) return;
    final selected = _format;
    setState(() { _busy = true; _failed = false; });
    ui.Image? image;
    try {
      _shareLog('share_render_started');
      await precacheImage(const AssetImage('assets/branding/share_logo_transparent.png'), context);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_valid || ModalRoute.of(context)?.isCurrent != true) return;
      final boundary = _capture.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) {
        throw StateError('share_boundary_missing');
      }
      image = await boundary.toImage(pixelRatio: 3);
      if (!_valid) return;
      if (image.width != selected.width || image.height != selected.height) {
        throw StateError('share_size_mismatch');
      }
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted || !_valid || ModalRoute.of(context)?.isCurrent != true) return;
      if (bytes == null) throw StateError('share_png_missing');
      _shareLog('share_render_succeeded');
      final copy = widget.copy;
      final headline = widget.record == null
          ? copy.shareTournamentHeadline
          : copy.shareRecordHeadline(widget.record!);
      _shareLog('share_sheet_requested');
      await _nativeShare.invokeMethod<void>('sharePng', {
        'png': bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        'text': 'Puzzle Duel — $headline',
      });
      if (_valid) _shareLog('share_sheet_returned');
    } catch (_) {
      _shareLog('share_failed', failed: true);
      if (_valid) setState(() => _failed = true);
    } finally {
      image?.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = widget.copy;
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      appBar: AppBar(title: Text(copy.shareChallenge)),
      body: SafeArea(
        child: !_valid
            ? Center(child: Text(copy.pick(
                'This share is no longer available.',
                'Bu paylaşım artık kullanılamıyor.',
              )))
            : LayoutBuilder(builder: (context, limits) {
                final cardWidth = _format.width / 3;
                final cardHeight = _format.height / 3;
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      children: [
                        for (final format in ShareExportFormat.values)
                          ChoiceChip(
                            label: Text(switch (format) {
                              ShareExportFormat.story => copy.pick('Story', 'Hikâye'),
                              ShareExportFormat.post => copy.pick('Post', 'Gönderi'),
                              ShareExportFormat.feed => copy.pick('Feed', 'Yatay'),
                            }),
                            selected: _format == format,
                            onSelected: _busy ? null : (_) => setState(() => _format = format),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: (limits.maxHeight * .66).clamp(200.0, 620.0).toDouble(),
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: RepaintBoundary(
                          key: _capture,
                          child: SizedBox(
                            width: cardWidth, height: cardHeight,
                            child: MediaQuery.withNoTextScaling(
                              child: ChallengeShareCard(
                                copy: copy, format: _format,
                                record: widget.record, tournament: widget.tournament,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      key: const Key('challenge-native-share'),
                      onPressed: _busy ? null : _share,
                      icon: _busy
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.share),
                      label: Text(copy.shareAction),
                    ),
                    if (_failed)
                      Text(copy.pick(
                        'Could not prepare the share. Please try again.',
                        'Paylaşım hazırlanamadı. Tekrar deneyebilirsin.',
                      )),
                    const SizedBox(height: 8),
                    Text(
                      copy.pick(
                        'Image sharing · Invitation links are not configured yet.',
                        'Görsel paylaşımı · Davet bağlantıları henüz hazır değil.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: GameTokens.textSecondary),
                    ),
                  ],
                );
              }),
      ),
    );
  }
}

/// Artwork only: no preview controls, advertisements or account identifiers.
final class ChallengeShareCard extends StatelessWidget {
  const ChallengeShareCard({
    super.key, required this.copy, required this.format, this.record, this.tournament,
  });

  final TournamentCopy copy;
  final ShareExportFormat format;
  final RecordShareData? record;
  final TournamentShareData? tournament;

  @override
  Widget build(BuildContext context) {
    final r = record;
    final t = tournament;
    final score = r?.score ?? t!.score;
    final headline = r == null ? copy.shareTournamentHeadline : copy.shareRecordHeadline(r);
    final scoreLabel = r == null ? copy.shareTotalScore : copy.shareRecordScoreLabel(r);
    final meta = r != null
        ? '${copy.shareRecordMode(r)}  ·  ${r.boardSize}×${r.boardSize}'
        : [
            if (t!.period == TournamentSharePeriod.weekly) copy.pick('Weekly', 'Haftalık'),
            if (t.category != 'ALL') copy.categoryLabel(t.category),
            if (t.rank != null) '${copy.shareRank} #${t.rank}',
            if (t.completed != null) '${copy.shareCompleted} ${t.completed}/6',
          ].join('  ·  ');
    final period = t == null ? '' : t.period == TournamentSharePeriod.weekly
        ? copy.weekRange(t.date) : copy.dayLabel(t.date);
    final snapshot = t?.rank == null ? '' : t!.isFinal
        ? copy.pick('Final ranking', 'Kesin sıralama')
        : copy.pick('Ranking snapshot', 'Anlık sıralama');
    final landscape = format == ShareExportFormat.feed;
    final isStory = format == ShareExportFormat.story;
    Widget fit(String value, double size, {FontWeight weight = FontWeight.w600, Color color = GameTokens.textPrimary}) =>
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, textAlign: TextAlign.center,
            style: TextStyle(fontSize: size, fontWeight: weight, color: color, height: 1.15)),
        );
    final heading = Text(
      headline.toUpperCase(),
      maxLines: 2,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: GameTokens.textPrimary,
        fontSize: landscape ? 17 : (isStory ? 24 : 20),
        fontStyle: FontStyle.italic,
        fontWeight: FontWeight.w800,
        height: 1.12,
      ),
    );
    final info = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (landscape) heading,
        if (landscape) const SizedBox(height: 5),
        fit(scoreLabel.toUpperCase(), 12, color: GameTokens.textSecondary),
        fit(copy.groupedScore(score), landscape ? 38 : 62, weight: FontWeight.w800),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: GameTokens.border),
              color: GameTokens.surface,
            ),
            child: fit(meta, 13),
          ),
        ],
        if (period.isNotEmpty) fit(period, 12, color: GameTokens.textSecondary),
        if (snapshot.isNotEmpty) fit(snapshot, 10, color: GameTokens.textSecondary),
      ],
    );
    return Semantics(
      label: 'Puzzle Duel. $headline. ${copy.groupedScore(score)}. $meta. $period. $snapshot',
      child: ExcludeSemantics(
        child: Container(
          color: GameTokens.bgDeep,
          padding: EdgeInsets.all(landscape ? 12 : 20),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: GameTokens.bgMid,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: GameTokens.border),
            ),
            child: Padding(
              padding: EdgeInsets.all(landscape ? 12 : 18),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset('assets/branding/share_logo_transparent.png',
                        width: landscape ? 22 : 34, height: landscape ? 22 : 34),
                      const SizedBox(width: 8),
                      Flexible(child: fit('PUZZLE DUEL', landscape ? 17 : 26,
                        weight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: landscape
                        ? Row(children: [
                            Expanded(child: _DecorativeBoard(record: r != null)),
                            const SizedBox(width: 16),
                            Expanded(flex: 2, child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(width: 240, child: info),
                            )),
                          ])
                        : Column(children: [
                            Icon(r == null ? Icons.emoji_events_outlined : Icons.bolt_outlined,
                              size: isStory ? 34 : 24, color: GameTokens.textPrimary),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: heading,
                            ),
                            Expanded(flex: isStory ? 6 : 5,
                              child: _DecorativeBoard(record: r != null)),
                            Expanded(flex: 4, child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(width: 280, child: info),
                            )),
                          ]),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: GameTokens.borderBright),
                      borderRadius: BorderRadius.circular(8),
                      color: GameTokens.surface,
                    ),
                    child: fit(copy.shareChallenge.toUpperCase(), landscape ? 12 : 16,
                      weight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _DecorativeBoard extends StatelessWidget {
  const _DecorativeBoard({required this.record});

  final bool record;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final side = constraints.biggest.shortestSide.clamp(0.0, 210.0).toDouble();
      return Center(
        child: Container(
          width: side,
          height: side,
          padding: EdgeInsets.all(side * .03),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: GameTokens.surface,
            border: Border.all(color: GameTokens.borderBright),
          ),
          child: Column(
            children: [
              for (var row = 0; row < 3; row++)
                Expanded(
                  child: Row(children: [
                    for (var col = 0; col < 3; col++)
                      Expanded(
                        child: LayoutBuilder(builder: (context, cellConstraints) {
                          final cell = cellConstraints.biggest.shortestSide;
                          return Padding(
                            padding: EdgeInsets.all(cell * .035),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: GameTokens.cellEmpty,
                                border: Border.all(color: GameTokens.gridLine),
                                borderRadius: BorderRadius.circular(cell * .13),
                              ),
                              child: Center(
                                child: PieceGlyph(
                                  piece: Piece(
                                    shape: Shape.values[
                                      record
                                          ? const [1, 2, 0, 0, 2, 1, 2, 1, 0][row * 3 + col]
                                          : (row + col) % 3
                                    ],
                                    direction: Direction.up,
                                  ),
                                  size: cell * .78,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                  ]),
                ),
            ],
          ),
        ),
      );
    });
  }
}
