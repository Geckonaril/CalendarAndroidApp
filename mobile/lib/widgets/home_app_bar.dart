import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/dates.dart';

/// Üst çubuk: menü, gösterilen ay, arama ve "bugün" düğmesi.
class HomeAppBar extends StatelessWidget {
  final DateTime month;

  /// Ay adının altındaki mini takvim açık mı?
  final bool isExpanded;

  final VoidCallback onTitleTap;
  final VoidCallback onSearch;
  final VoidCallback onToday;

  const HomeAppBar({
    super.key,
    required this.month,
    required this.isExpanded,
    required this.onTitleTap,
    required this.onSearch,
    required this.onToday,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Takvimler ve ayarlar',
            onPressed: Scaffold.of(context).openDrawer,
            icon: const Icon(Icons.menu_rounded),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTitleTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: _MonthTitle(month: month)),
                      AnimatedRotation(
                        turns: isExpanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: Icon(
                          Icons.expand_more_rounded,
                          color: context.colors.muted,
                          semanticLabel: 'Tarih seç',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Etkinliklerde ara',
            onPressed: onSearch,
            icon: const Icon(Icons.search_rounded),
          ),
          _TodayButton(onPressed: onToday),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _MonthTitle extends StatelessWidget {
  final DateTime month;

  const _MonthTitle({required this.month});

  @override
  Widget build(BuildContext context) {
    final showYear = month.year != DateTime.now().year;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.centerLeft,
        children: [...previous, ?current],
      ),
      child: Text.rich(
        key: ValueKey(Dates.monthIndex(month)),
        TextSpan(
          text: Dates.monthName(month),
          children: [
            if (showYear)
              TextSpan(
                text: ' ${month.year}',
                style: TextStyle(
                  fontWeight: FontWeight.w400,
                  color: context.colors.muted,
                ),
              ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.text.headlineSmall,
      ),
    );
  }
}

/// Üzerinde bugünün tarihi yazan takvim yaprağı.
class _TodayButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _TodayButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final color = context.scheme.onSurface;

    return IconButton(
      tooltip: 'Bugüne git',
      onPressed: onPressed,
      icon: Container(
        width: 23,
        height: 23,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6.5),
          border: Border.all(color: color, width: 1.8),
        ),
        child: Column(
          children: [
            Container(height: 3, color: color),
            Expanded(
              child: FittedBox(
                child: Text(
                  '${DateTime.now().day}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: color,
                    height: 1.15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
