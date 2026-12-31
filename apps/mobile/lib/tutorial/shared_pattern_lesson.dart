import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Examples are deliberately small enough for every game board. The test
/// checks the exact cells against the authoritative shared matcher.
final class SharedPatternExample {
  const SharedPatternExample(
    this.id,
    this.tr,
    this.en,
    this.rows, {
    this.clears = true,
    this.shape = Shape.circle,
  });

  final String id;
  final String tr;
  final String en;
  final List<String> rows;
  final bool clears;
  // Presentation example only: the same geometry works for any stone shape.
  final Shape shape;

  List<List<Piece?>> board({Shape? shapeOverride}) => [
    for (var y = 0; y < 5; y++)
      [
        for (var x = 0; x < 5; x++)
          if (y < rows.length && x < rows[y].length && rows[y][x] == 'X')
            Piece(
              shape: shapeOverride ?? shape,
              direction: Direction.values[(x + y) % 4],
            )
          else
            null,
      ],
  ];
}

const sharedPatternExamples = [
  SharedPatternExample(
    'horizontal',
    'Yatay üçlü',
    'Horizontal run',
    ['XXX'],
    shape: Shape.triangle,
  ),
  SharedPatternExample(
    'vertical',
    'Dikey üçlü',
    'Vertical run',
    ['X', 'X', 'X'],
    shape: Shape.circle,
  ),
  SharedPatternExample(
    'square',
    'Kare',
    'Square',
    ['XX', 'XX'],
    shape: Shape.diamond,
  ),
  SharedPatternExample(
    'l',
    'L şekli (4 × 3)',
    'L shape (4 × 3)',
    [
      'X..',
      'X..',
      'X..',
      'XXX',
    ],
    shape: Shape.triangle,
  ),
  SharedPatternExample(
    't',
    'T şekli',
    'T shape',
    ['XXXXX', '..X..', '..X..'],
    shape: Shape.circle,
  ),
  SharedPatternExample(
    's',
    'S şekli',
    'S shape',
    ['.XX', 'XX.'],
    shape: Shape.diamond,
  ),
  SharedPatternExample(
    'z',
    'Z şekli',
    'Z shape',
    ['XX.', '.XX'],
    shape: Shape.triangle,
  ),
  SharedPatternExample(
    's-scaled',
    'Uzun S şekli',
    'Extended S shape',
    [
      'XXX..',
      '..X..',
      '..XXX',
    ],
    shape: Shape.diamond,
  ),
  SharedPatternExample(
    'plus',
    'Artı şekli',
    'Plus shape',
    ['.X.', 'XXX', '.X.'],
    shape: Shape.circle,
  ),
  SharedPatternExample(
    'u',
    'U şekli',
    'U shape',
    ['X.X', 'X.X', 'XXX'],
    shape: Shape.triangle,
  ),
  SharedPatternExample(
    'diagonal',
    'Çapraz üçlü',
    'Diagonal triple',
    [
      'X..',
      '.X.',
      '..X',
    ],
    clears: false,
    shape: Shape.diamond,
  ),
  SharedPatternExample(
    'corner',
    'Köşe üçlüsü',
    'Corner triple',
    [
      'XX',
      'X.',
    ],
    clears: false,
    shape: Shape.circle,
  ),
  SharedPatternExample(
    'staircase',
    'Merdiven',
    'Staircase',
    [
      '.XX',
      'XX.',
      'X..',
    ],
    shape: Shape.triangle,
  ),
  SharedPatternExample(
    'separate-pairs',
    'Ayrık ikililer',
    'Separate pairs',
    [
      'XX..',
      '..XX',
    ],
    clears: false,
    shape: Shape.diamond,
  ),
];

/// Reference gallery displayed after the existing guided moves. It is also
/// reachable by reopening How to Play; no gameplay or reward side effects.
final class SharedPatternLesson extends StatelessWidget {
  const SharedPatternLesson({super.key, required this.turkish, this.catalogHeight});

  final double? catalogHeight;

  final bool turkish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          turkish ? 'Patlama şekilleri' : 'Matching patterns',
          style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          turkish
              ? 'Aynı şekilli taşlar eşleşir. Örnek renkleri kuralları değiştirmez. Döndürme, aynalama ve uzatma geçerlidir. Keyfî gruplar patlamaz.'
              : 'Match stones of the same shape. Example colors do not change the rules. Rotations, mirrors and extensions count. Arbitrary clusters do not.',
          style: theme.bodySmall,
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: catalogHeight ?? (MediaQuery.sizeOf(context).height * 0.23)
              .clamp(100.0, 220.0)
              .toDouble(),
          child: ClipRect(
            child: ListView(
              key: const Key('shared-pattern-scroll'),
              primary: false,
              padding: EdgeInsets.zero,
              children: [
                for (final example in sharedPatternExamples)
                  _PatternTile(example: example, turkish: turkish),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

final class _PatternTile extends StatelessWidget {
  const _PatternTile({required this.example, required this.turkish});

  final SharedPatternExample example;
  final bool turkish;

  @override
  Widget build(BuildContext context) {
    final label = turkish ? example.tr : example.en;
    final result = example.clears
        ? (turkish ? 'Patlar' : 'Matches')
        : (turkish ? 'Patlamaz' : 'Does not match');
    final columns = example.rows.fold<int>(
      0,
      (max, row) => row.length > max ? row.length : max,
    );
    return Semantics(
      key: Key('shared-pattern-${example.id}'),
      label: '$label, $result',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 110,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var y = 0; y < example.rows.length; y++)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var x = 0; x < columns; x++)
                            SizedBox.square(
                              dimension: 22,
                              child: x < example.rows[y].length &&
                                      example.rows[y][x] == 'X'
                                  ? PieceGlyph(
                                      size: 22,
                                      piece: Piece(
                                        shape: example.shape,
                                        direction:
                                            Direction.values[(x + y) % 4],
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label),
                  Text(
                    result,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: example.clears
                          ? GameTokens.accent
                          : GameTokens.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Direct reference, including for players who completed old onboarding.
void showSharedPatternCatalog(BuildContext context, {required bool turkish,
    VoidCallback? onTutorial}) {
  showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
    content: SizedBox(width: 420, child: SharedPatternLesson(
      turkish: turkish,
      catalogHeight: MediaQuery.sizeOf(dialogContext).height * 0.43,
    )),
    actions: [
      if (onTutorial != null) TextButton(
        key: const Key('pattern-catalog-tutorial'),
        onPressed: () { Navigator.pop(dialogContext); onTutorial(); },
        child: Text(turkish ? 'Nasıl oynanır?' : 'How to play'),
      ),
      TextButton(onPressed: () => Navigator.pop(dialogContext),
        child: Text(turkish ? 'Kapat' : 'Close')),
    ],
  ));
}
