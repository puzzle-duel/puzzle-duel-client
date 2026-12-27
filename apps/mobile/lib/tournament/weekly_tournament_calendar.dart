import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/weekly_tournament_overview.dart';

/// Owner-approved 4+3 weekly day selector inside the Home tournament card.
final class WeeklyTournamentCalendar extends StatelessWidget {
  const WeeklyTournamentCalendar({
    super.key,
    required this.overview,
    required this.selectedDate,
    required this.onSelect,
    required this.accountScoped,
    this.compact = false,
  });

  final WeeklyTournamentOverview overview;
  final String? selectedDate;
  final ValueChanged<String> onSelect;
  final bool accountScoped;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final days = overview.days;
    if (days.length != 7) return const SizedBox.shrink();
    if (compact) {
      return _DayRow(
        key: const Key('weekly-tournament-calendar'),
        days: days,
        selectedDate: selectedDate,
        onSelect: onSelect,
        accountScoped: accountScoped,
        compact: true,
      );
    }
    final top = days.take(4).toList(growable: false);
    final bottom = days.skip(4).toList(growable: false);
    return Column(
      key: const Key('weekly-tournament-calendar'),
      children: [
        _DayRow(
          days: top,
          selectedDate: selectedDate,
          onSelect: onSelect,
          accountScoped: accountScoped,
        ),
        const SizedBox(height: GameTokens.spaceSm),
        _DayRow(
          days: bottom,
          selectedDate: selectedDate,
          onSelect: onSelect,
          accountScoped: accountScoped,
        ),
      ],
    );
  }
}

final class _DayRow extends StatelessWidget {
  const _DayRow({
    super.key,
    required this.days,
    required this.selectedDate,
    required this.onSelect,
    required this.accountScoped,
    this.compact = false,
  });

  final List<WeeklyTournamentDay> days;
  final String? selectedDate;
  final ValueChanged<String> onSelect;
  final bool accountScoped;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Row(
          children: [
            for (var i = 0; i < days.length; i++) ...[
              if (i > 0) const SizedBox(width: GameTokens.spaceXs),
              Expanded(
                child: _DayCard(
                  day: days[i],
                  selected: days[i].date == selectedDate,
                  onSelect: onSelect,
                  accountScoped: accountScoped,
                  compact: compact,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

final class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.day,
    required this.selected,
    required this.onSelect,
    required this.accountScoped,
    this.compact = false,
  });

  final WeeklyTournamentDay day;
  final bool selected;
  final ValueChanged<String> onSelect;
  final bool accountScoped;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final locale = TournamentLocale.of(context);
    final style = _styleFor(day, accountScoped: accountScoped);
    final weekday = _weekdayShort(day.date, locale);
    final dayNumber = _dayOfMonth(day.date);
    final title = dayNumber == null ? weekday : '$weekday $dayNumber';
    final semantics = [
      _fullDateLabel(day.date, locale),
      style.label(copy),
      if (day.isToday) copy.readyHeadline,
      if (selected) 'selected',
    ].join('. ');
    return Semantics(
      button: true,
      selected: selected,
      label: semantics,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('week-day-${day.date}'),
          onTap: () => onSelect(day.date),
          borderRadius: BorderRadius.circular(GameTokens.radiusSm),
          child: Ink(
            decoration: BoxDecoration(
              color: style.fill,
              borderRadius: BorderRadius.circular(GameTokens.radiusSm),
              border: Border.all(
                color: selected ? GameTokens.accent : style.border,
                width: selected ? 2 : 1.2,
              ),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: compact ? 36 : (selected ? 48 : 49.6),
              ),
              child: Padding(
                // Ink includes the border in its implicit padding. Reserve the
                // same 2px inset even for an unselected 1.2px border.
                padding: EdgeInsets.symmetric(
                  horizontal: selected ? 2 : 2.8,
                  vertical: compact ? 3 : (selected ? 6 : 6.8),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      compact ? weekday : title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: style.foreground,
                        fontWeight: FontWeight.w800,
                        fontSize: compact ? 9 : 11,
                      ),
                    ),
                    SizedBox(height: compact ? 1 : 2),
                    Icon(
                      style.icon,
                      size: compact ? 12 : 16,
                      color: style.foreground,
                    ),
                    if (!compact && style.shortLabel != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        style.shortLabel!(copy, day),
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: style.foreground,
                          fontWeight: FontWeight.w700,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _DayVisual {
  const _DayVisual({
    required this.border,
    required this.fill,
    required this.foreground,
    required this.icon,
    required this.label,
    this.shortLabel,
  });

  final Color border;
  final Color fill;
  final Color foreground;
  final IconData icon;
  final String Function(TournamentCopy copy) label;
  final String Function(TournamentCopy copy, WeeklyTournamentDay day)?
  shortLabel;
}

_DayVisual _styleFor(WeeklyTournamentDay day, {required bool accountScoped}) {
  // Guest/public: never imply personal completion or catch-up playability.
  if (!accountScoped) {
    if (day.status == WeeklyDayStatus.lockedFuture) {
      return _DayVisual(
        border: GameTokens.border,
        fill: GameTokens.surface.withValues(alpha: 0.55),
        foreground: GameTokens.textMuted,
        icon: Icons.lock_rounded,
        label: (c) => c.notAvailableYet,
        shortLabel: null,
      );
    }
    if (day.isToday) {
      return _DayVisual(
        border: GameTokens.accent,
        fill: GameTokens.accent.withValues(alpha: 0.14),
        foreground: GameTokens.accent,
        icon: Icons.play_circle_filled_rounded,
        label: (c) => c.playDayLabel,
        shortLabel: null,
      );
    }
    // Past / open public days: neutral outline (not amber "Oyna").
    return _DayVisual(
      border: GameTokens.border,
      fill: GameTokens.surface.withValues(alpha: 0.35),
      foreground: GameTokens.textPrimary,
      icon: Icons.radio_button_unchecked_rounded,
      label: (c) => c.weeklyTournament,
      shortLabel: null,
    );
  }

  return switch (day.status) {
    WeeklyDayStatus.completed => _DayVisual(
      border: GameTokens.success,
      fill: GameTokens.success.withValues(alpha: 0.12),
      foreground: GameTokens.success,
      icon: Icons.check_rounded,
      label: (c) => c.completedDayLabel,
      shortLabel: (c, _) => c.completedDayLabel,
    ),
    WeeklyDayStatus.availablePast => _DayVisual(
      border: GameTokens.scoreGlow,
      fill: GameTokens.scoreGlow.withValues(alpha: 0.12),
      foreground: GameTokens.scoreGlow,
      icon: Icons.play_arrow_rounded,
      label: (c) => c.playDayLabel,
      shortLabel: (c, _) => c.playDayLabel,
    ),
    WeeklyDayStatus.availableToday => _DayVisual(
      border: GameTokens.accent,
      fill: GameTokens.accent.withValues(alpha: 0.14),
      foreground: GameTokens.accent,
      icon: Icons.play_circle_filled_rounded,
      label: (c) => c.playDayLabel,
      shortLabel: (c, _) => c.playDayLabel,
    ),
    WeeklyDayStatus.inProgress => _DayVisual(
      border: GameTokens.accent,
      fill: GameTokens.accent.withValues(alpha: 0.12),
      foreground: GameTokens.accent,
      icon: Icons.timelapse_rounded,
      label: (c) => c.continueTournament,
      shortLabel: (c, d) => '${d.completedBoardCount}/${d.totalBoardCount}',
    ),
    WeeklyDayStatus.lockedFuture => _DayVisual(
      border: GameTokens.border,
      fill: GameTokens.surface.withValues(alpha: 0.55),
      foreground: GameTokens.textMuted,
      icon: Icons.lock_rounded,
      label: (c) => c.notAvailableYet,
      shortLabel: (c, _) => c.pick('Locked', 'Kilit'),
    ),
    WeeklyDayStatus.closed ||
    WeeklyDayStatus.unavailable ||
    WeeklyDayStatus.unknown => _DayVisual(
      border: GameTokens.border,
      fill: GameTokens.surface.withValues(alpha: 0.4),
      foreground: GameTokens.textMuted,
      icon: Icons.help_outline_rounded,
      label: (c) => c.weekClosed,
      shortLabel: (c, _) => c.pick('Closed', 'Kapalı'),
    ),
  };
}

String _weekdayShort(String date, Locale locale) {
  final parsed = DateTime.tryParse('${date}T00:00:00.000Z');
  if (parsed == null) return date;
  const tr = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
  const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final labels = locale.languageCode == 'tr' ? tr : en;
  return labels[(parsed.weekday + 6) % 7];
}

int? _dayOfMonth(String date) {
  final parsed = DateTime.tryParse('${date}T00:00:00.000Z');
  return parsed?.day;
}

String _fullDateLabel(String date, Locale locale) {
  final parsed = DateTime.tryParse('${date}T00:00:00.000Z');
  if (parsed == null) return date;
  final monthsTr = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];
  final monthsEn = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final months = locale.languageCode == 'tr' ? monthsTr : monthsEn;
  return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}';
}
