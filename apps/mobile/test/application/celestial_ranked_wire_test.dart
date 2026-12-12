import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/tournament/ranked_rules.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

Map<String, String> stone(String shape, String direction) =>
    {'shape': shape, 'direction': direction};
Map<String, Object?> coord(int r, int c) => {'row': r, 'column': c};

void main() {
  test('public recursive trace reuses renderer with no local prediction or future supply', () async {
    final circle = stone('circle', 'down');
    final diamond = stone('diamond', 'right');
    final upDiamond = stone('diamond', 'up');
    final upTriangle = stone('triangle', 'up');
    final upCircle = stone('circle', 'up');
    final empty = List<Object?>.filled(5, null);
    final row1 = [circle, upDiamond, upTriangle, null, null];
    final row2 = [upDiamond, null, null, upTriangle, upCircle];
    final row3 = [null, upCircle, upDiamond, null, upTriangle];
    final row4 = [upCircle, null, upTriangle, upDiamond, null];
    final row5 = [upTriangle, upCircle, null, null, upDiamond];
    final row6 = [null, upTriangle, upCircle, upDiamond, null];
    final beforeHash = List.filled(64, 'a').join();
    final afterHash = List.filled(64, 'b').join();
    final digest = List.filled(64, 'c').join();
    final offers = [
      {'kind': 'piece', ...diamond},
      {'kind': 'piece', ...circle},
      {'kind': 'piece', ...upTriangle},
    ];
    Map<String, Object?> snapshot({
      required List<List<Object?>> cells,
      required List<List<int>> blocked,
      required int turns,
      required int score,
      required int cursor,
      required List<List<Object?>> preview,
      required String hash,
    }) => {
      'contract': kCelestialRankedRules,
      'generatorVersion': kCelestialRankedGenerator,
      'balanceVersion': kCelestialRankedBalance,
      'rowPlanDigest': digest,
      'cursor': cursor,
      'preview': preview,
      'stateHash': hash,
      'board': {
        'rulesVersion': 'core-001.v3',
        'boardSize': 5,
        'moveLimit': 15,
        'blocked': blocked,
        'cells': cells,
        'offers': offers,
        'turnsUsed': turns,
        'score': score,
        'status': 'in_progress',
        'terminalReason': null,
      },
    };
    final preRaw = snapshot(
      cells: [
        [circle, null, null, null, null],
        [circle, null, null, null, null],
        empty, empty, [null, null, diamond, diamond, null],
      ],
      blocked: [[2, 0]], turns: 0, score: 0, cursor: 0,
      preview: [row1,row2,row3,row4], hash: beforeHash,
    );
    final postRaw = snapshot(
      cells: [row2, [null,upDiamond,upTriangle,null,null], empty, empty, empty],
      blocked: [[4, 0]], turns: 1, score: 900, cursor: 2,
      preview: [row3,row4,row5,row6], hash: afterHash,
    );
    final events = <Map<String, Object?>>[
      {'kind':'wave','rowNumber':0,'matchGroupCount':1,'wave':{
        'wave':1,'cleared':[coord(4,2),coord(4,3),coord(4,4)],
        'moved':[],'scoreDelta':300}},
      {'kind':'row','rowIndex':0,'entered':row1,'exited':empty,
        'blockedAfter':[coord(3,0)],'preview':[row2,row3,row4,row5]},
      {'kind':'wave','rowNumber':1,'matchGroupCount':1,'wave':{
        'wave':2,'cleared':[coord(0,0),coord(1,0),coord(2,0)],
        'moved':[],'scoreDelta':600}},
      {'kind':'row','rowIndex':1,'entered':row2,'exited':empty,
        'blockedAfter':[coord(4,0)],'preview':[row3,row4,row5,row6]},
    ];
    final receipt = <String,Object?>{
      'version':kCelestialRankedPresentation,
      'beforeHash':beforeHash,'afterHash':afterHash,
      'placement':{'offerIndex':0,'tap':[4,4],'landing':[4,4]},
      'comboCount':2,'scoreDelta':900,'events':events,'snapshot':postRaw,
    };
    expect(() => parseRankedBoardState(preRaw),throwsFormatException);
    final pre = parseRankedBoardState(preRaw, allowCelestial:true).celestial!;
    final move = Move(offerIndex:0,tap:Coordinate(row:4,column:4));
    CelestialRankedPresentation decode(Object? raw) =>
      parseCelestialRankedPresentation(raw,pre:pre,move:move,expectedAfterHash:afterHash);
    final presentation = decode(receipt);
    expect(presentation.applied.comboCount,2);
    expect(presentation.applied.scoreDelta,900);
    expect(presentation.flowSteps,hasLength(2));
    expect(presentation.seamWaves.single.rowNumber,1);
    expect(() => decode({...receipt,'comboCount':3}),throwsFormatException);
    expect(() => decode({...receipt,'events':events.reversed.toList()}),throwsFormatException);
    expect(() => decode({...receipt,'beforeHash':afterHash}),throwsFormatException);
    expect(() => parseCelestialRankedPublicBoard({...preRaw,'supply':{}}),throwsFormatException);
    final session = GameSession();
    addTearDown(session.dispose);
    session.showAuthoritative(pre.board,celestial:pre);
    session.selectOffer(0);
    expect(session.submitTap(move.tap),isFalse);
    expect(session.applyMoveCallCount,0);
    expect(session.view.celestialQueue,pre.preview);
    // Hold the network response: presentation only, no gameplay changes.
    final response = Completer<void>();
    session.onAuthoritativeTap = (_, _) => response.future;
    expect(session.submitTap(move.tap), isTrue);
    final pending = session.view.pendingRankedPlacement!;
    expect(pending.landing, presentation.applied.landing);
    expect(session.view.canonicalState, pre.board);
    expect(session.view.score, 0);
    expect(session.view.movesRemaining, 15);
    expect(session.view.celestialQueue, pre.preview);
    expect(session.submitTap(move.tap), isFalse);
    expect(session.applyMoveCallCount, 0);
    // Unknown outcome hides the preview and blocks another tap.
    session.markAuthoritativeUnknown();
    expect(session.view.pendingRankedPlacement, isNull);
    expect(session.submitTap(move.tap), isFalse);
    response.complete();
    await Future<void>.delayed(Duration.zero);
    expect(session.applyRankedCelestialPresentation(presentation),presentation.applied);
    expect(session.view.activeScript?.pendingRankedPlacement, same(pending));
    expect(session.view.activeScript?.celestialFlow,presentation);
    expect(session.view.score,900);
    expect(session.view.celestialQueue,pre.preview);
    final generation = session.view.generation;
    final resolutionId = session.view.activeResolutionId;
    session.showCelestialFlowProgress(generation:generation,resolutionId:resolutionId,completed:2);
    expect(session.view.celestialQueue,presentation.snapshot.preview);
    session.completeResolution(generation:generation,resolutionId:resolutionId);
    expect(session.applyRankedCelestialPresentation(presentation),isNull);
    expect(session.applyMoveCallCount,0);
    session.showAuthoritative(pre.board, celestial: pre);
    final rejected = Completer<void>();
    session.onAuthoritativeTap = (_, _) => rejected.future;
    session.selectOffer(0);
    expect(session.submitTap(move.tap), isTrue);
    expect(session.view.pendingRankedPlacement, isNotNull);
    session.showServerRejection('STATE_CONFLICT');
    expect(session.view.pendingRankedPlacement, isNull);
    expect(session.view.canonicalState, pre.board);
    rejected.complete();
    await Future<void>.delayed(Duration.zero);
    session.selectOffer(0);
    final late = Completer<void>();
    session.onAuthoritativeTap = (_, _) => late.future;
    expect(session.submitTap(move.tap), isTrue);
    session.returnToMenu();
    late.complete();
    await Future<void>.delayed(Duration.zero);
    expect(session.view.pendingRankedPlacement, isNull);
    expect(session.view.celestialQueue,isNull);
  });
}
