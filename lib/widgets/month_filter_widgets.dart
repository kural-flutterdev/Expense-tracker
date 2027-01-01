import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../models/transaction.dart';
import '../models/transaction_type.dart';
import '../utilities/app_colors.dart';

/// Result returned from [MonthPickerSheet.show].
class MonthPickerResult {
  final DateTime? month;
  final bool isAllTime;

  const MonthPickerResult({
    this.month,
    this.isAllTime = false,
  });
}

bool isSameCalendarMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;

DateTime normalizeCalendarMonth(DateTime date) =>
    DateTime(date.year, date.month, 1);

/// Compact month stepper + picker trigger shared across dashboard and ledger screens.
class MonthNavigatorBar extends StatelessWidget {
  final DateTime? selectedMonth;
  final DateTime currentMonth;
  final VoidCallback onPreviousMonth;
  final VoidCallback? onNextMonth;
  final VoidCallback onSelectMonthTap;
  final VoidCallback? onResetToCurrentMonth;

  const MonthNavigatorBar({
    super.key,
    required this.selectedMonth,
    required this.currentMonth,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onSelectMonthTap,
    this.onResetToCurrentMonth,
  });

  @override
  Widget build(BuildContext context) {
    final bool isAllTime = selectedMonth == null;
    final bool isCurrent =
        selectedMonth != null && isSameCalendarMonth(selectedMonth!, currentMonth);
    final String label = isAllTime
        ? 'All Time'
        : DateFormat('MMMM yyyy').format(selectedMonth!);

    return Row(
      children: [
        Expanded(
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: AppColor.surfaceContainerLow,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: AppColor.outlineVariant.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                _StepperIconButton(
                  key: const Key('month_prev_button'),
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Previous Month',
                  onTap: onPreviousMonth,
                ),
                Expanded(
                  child: InkWell(
                    key: const Key('month_picker_button'),
                    onTap: onSelectMonthTap,
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isAllTime
                                ? Icons.all_inclusive_rounded
                                : Icons.calendar_month_rounded,
                            size: 15,
                            color: AppColor.primary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColor.onSurface,
                              ),
                            ),
                          ),
                          if (isCurrent) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColor.primary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Current',
                                style: GoogleFonts.inter(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: AppColor.primary,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.expand_more_rounded,
                            size: 16,
                            color: AppColor.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                _StepperIconButton(
                  key: const Key('month_next_button'),
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Next Month',
                  onTap: onNextMonth,
                ),
              ],
            ),
          ),
        ),
        if (!isCurrent && onResetToCurrentMonth != null) ...[
          const SizedBox(width: 8),
          InkWell(
            key: const Key('month_reset_button'),
            onTap: onResetToCurrentMonth,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColor.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColor.primary.withValues(alpha: 0.45),
                ),
              ),
              child: Center(
                child: Text(
                  'This Month',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColor.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StepperIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _StepperIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      icon: Icon(
        icon,
        size: 20,
        color: enabled
            ? AppColor.onSurface
            : AppColor.outlineVariant.withValues(alpha: 0.55),
      ),
    );
  }
}

/// Dark OLED modal sheet for selecting any calendar month (or All Time).
class MonthPickerSheet extends StatefulWidget {
  final DateTime? selectedMonth;
  final List<Transaction> transactions;
  final bool allowAllTime;

  const MonthPickerSheet({
    super.key,
    required this.selectedMonth,
    required this.transactions,
    this.allowAllTime = true,
  });

  static Future<MonthPickerResult?> show(
    BuildContext context, {
    required DateTime? selectedMonth,
    required List<Transaction> transactions,
    bool allowAllTime = true,
  }) {
    return showModalBottomSheet<MonthPickerResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColor.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => MonthPickerSheet(
        selectedMonth: selectedMonth,
        transactions: transactions,
        allowAllTime: allowAllTime,
      ),
    );
  }

  @override
  State<MonthPickerSheet> createState() => _MonthPickerSheetState();
}

class _MonthActivityStats {
  int count = 0;
  double income = 0.0;
  double expense = 0.0;
}

class _MonthPickerSheetState extends State<MonthPickerSheet> {
  late int _displayYear;
  late DateTime _currentMonth;
  late int _minYear;
  late int _maxYear;
  late Map<DateTime, _MonthActivityStats> _activityMap;
  late List<DateTime> _activeMonths;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _currentMonth = DateTime(now.year, now.month, 1);
    _displayYear = (widget.selectedMonth ?? _currentMonth).year;

    final map = <DateTime, _MonthActivityStats>{};
    int earliestYear = math.min(2020, now.year);
    int latestYear = now.year;

    for (final tx in widget.transactions) {
      final key = DateTime(tx.date.year, tx.date.month, 1);
      final stats = map.putIfAbsent(key, _MonthActivityStats.new);
      stats.count++;
      if (tx.type == TransactionType.income) {
        stats.income += tx.amount;
      } else {
        stats.expense += tx.amount;
      }
      if (tx.date.year < earliestYear) earliestYear = tx.date.year;
      if (tx.date.year > latestYear) latestYear = tx.date.year;
    }

    _activityMap = map;
    _activeMonths = map.keys.toList()..sort((a, b) => b.compareTo(a));
    _minYear = earliestYear;
    _maxYear = latestYear;
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.80;
    final bool isAllTimeSelected = widget.selectedMonth == null;
    final bool isCurrentSelected = widget.selectedMonth != null &&
        isSameCalendarMonth(widget.selectedMonth!, _currentMonth);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColor.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColor.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.calendar_month_rounded,
                      color: AppColor.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Filter by Month',
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColor.onSurface,
                          ),
                        ),
                        Text(
                          'Each month starts fresh at zero unless transactions exist',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: AppColor.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Quick Shortcuts: This Month & All Time
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildQuickChip(
                    key: const Key('month_sheet_current'),
                    icon: Icons.today_rounded,
                    label:
                        'This Month (${DateFormat('MMM yyyy').format(_currentMonth)})',
                    isSelected: isCurrentSelected,
                    onTap: () => Navigator.pop(
                      context,
                      MonthPickerResult(month: _currentMonth),
                    ),
                  ),
                  if (widget.allowAllTime)
                    _buildQuickChip(
                      key: const Key('month_sheet_all_time'),
                      icon: Icons.all_inclusive_rounded,
                      label: 'All Time',
                      isSelected: isAllTimeSelected,
                      onTap: () => Navigator.pop(
                        context,
                        const MonthPickerResult(isAllTime: true),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Year Selector Header
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColor.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColor.outlineVariant.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      key: const Key('month_sheet_prev_year'),
                      onPressed: _displayYear > _minYear
                          ? () => setState(() => _displayYear--)
                          : null,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        color: _displayYear > _minYear
                            ? AppColor.onSurface
                            : AppColor.outlineVariant.withValues(alpha: 0.4),
                      ),
                    ),
                    Text(
                      '$_displayYear',
                      style: GoogleFonts.outfit(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColor.onSurface,
                      ),
                    ),
                    IconButton(
                      key: const Key('month_sheet_next_year'),
                      onPressed: _displayYear < _maxYear
                          ? () => setState(() => _displayYear++)
                          : null,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.chevron_right_rounded,
                        color: _displayYear < _maxYear
                            ? AppColor.onSurface
                            : AppColor.outlineVariant.withValues(alpha: 0.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 12-Month Grid
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 12,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.9,
                ),
                itemBuilder: (context, index) {
                  final monthNum = index + 1;
                  final monthDate = DateTime(_displayYear, monthNum, 1);
                  final stats = _activityMap[monthDate];
                  final hasActivity = stats != null && stats.count > 0;
                  final isCurrent = isSameCalendarMonth(monthDate, _currentMonth);
                  final isFutureEmpty =
                      monthDate.isAfter(_currentMonth) && !hasActivity;
                  final isSelected = widget.selectedMonth != null &&
                      isSameCalendarMonth(widget.selectedMonth!, monthDate);

                  final String subText;
                  if (hasActivity) {
                    subText =
                        '${stats.count} ${stats.count == 1 ? 'txn' : 'txns'}';
                  } else if (isCurrent) {
                    subText = 'Current';
                  } else if (isFutureEmpty) {
                    subText = 'Upcoming';
                  } else {
                    subText = 'No txns';
                  }

                  return InkWell(
                    key: Key('month_grid_${_displayYear}_$monthNum'),
                    onTap: isFutureEmpty
                        ? null
                        : () => Navigator.pop(
                              context,
                              MonthPickerResult(month: monthDate),
                            ),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColor.primary.withValues(alpha: 0.16)
                            : (isFutureEmpty
                                ? AppColor.surfaceContainerLowest
                                    .withValues(alpha: 0.5)
                                : AppColor.surfaceContainerLow),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? AppColor.primary
                              : (isCurrent
                                  ? AppColor.primary.withValues(alpha: 0.4)
                                  : AppColor.outlineVariant
                                      .withValues(alpha: 0.28)),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                DateFormat('MMM').format(monthDate),
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isFutureEmpty
                                      ? AppColor.outline.withValues(alpha: 0.5)
                                      : (isSelected
                                          ? AppColor.primary
                                          : AppColor.onSurface),
                                ),
                              ),
                              if (hasActivity) ...[
                                const SizedBox(width: 4),
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: stats.expense > 0
                                        ? AppColor.tertiary
                                        : AppColor.primary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight:
                                  hasActivity ? FontWeight.w600 : FontWeight.w400,
                              color: isFutureEmpty
                                  ? AppColor.outline.withValues(alpha: 0.45)
                                  : (hasActivity
                                      ? AppColor.primary
                                      : AppColor.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              if (_activeMonths.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'MONTHS WITH ACTIVITY',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColor.onSurfaceVariant,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _activeMonths.map((monthDate) {
                      final stats = _activityMap[monthDate]!;
                      final isSelected = widget.selectedMonth != null &&
                          isSameCalendarMonth(widget.selectedMonth!, monthDate);
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InkWell(
                          key: Key(
                            'active_month_chip_${monthDate.year}_${monthDate.month}',
                          ),
                          onTap: () => Navigator.pop(
                            context,
                            MonthPickerResult(month: monthDate),
                          ),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColor.primary
                                  : AppColor.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isSelected
                                    ? AppColor.primary
                                    : AppColor.outlineVariant
                                        .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              '${DateFormat('MMM yyyy').format(monthDate)} (${stats.count})',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? AppColor.onPrimary
                                    : AppColor.onSurface,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickChip({
    Key? key,
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColor.primary
              : AppColor.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected
                ? AppColor.primary
                : AppColor.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? AppColor.onPrimary : AppColor.primary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isSelected ? AppColor.onPrimary : AppColor.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
