import 'dart:convert';
import 'dart:io';

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  final play = startWomboPlay(42);
  final offers = womboOfferStream(42, count: 6);
  final payload = {
    'seed': 42,
    'profileId': play.profile.id,
    'rulesetId': kWomboRulesetId,
    'generatorId': kWomboGeneratorId,
    'blocked': [
      for (final cell in play.board.blocked)
        {'row': cell.row, 'column': cell.column},
    ],
    'score': play.board.score,
    'offers': [
      for (final offer in play.board.offers)
        {
          'shape': offer.pieceOrNull!.shape.wire,
          'direction': offer.pieceOrNull!.direction.wire,
        },
    ],
    'offerStream': [
      for (final piece in offers)
        {'shape': piece.shape.wire, 'direction': piece.direction.wire},
    ],
    'cells': [
      for (final row in play.board.cells)
        [
          for (final cell in row)
            cell == null
                ? null
                : {'shape': cell.shape.wire, 'direction': cell.direction.wire},
        ],
    ],
  };
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(payload));
}
