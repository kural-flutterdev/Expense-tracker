import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/transaction.dart';
import '../utilities/app_colors.dart';
import '../utilities/app_theme.dart';
import '../utilities/currency_formatter.dart';
import '../utilities/export_helper.dart';
import '../utilities/transaction_provider.dart';
import '../widgets/month_filter_widgets.dart';
import '../widgets/user_avatar.dart';

enum TimeframeOption {
  thisMonth,
  lastMonth,
  yearly,
  allTime,
  specificMonth,
}

class TimeframeConfig {
  final TimeframeOption option;
  final String label;
  final String cardTitle;
  final DateTime? startDate;
  final DateTime? endDate;

  const TimeframeConfig({
    required this.option,
    required this.label,
    required this.cardTitle,
    this.startDate,
    this.endDate,
  });
}

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  TimeframeOption _selectedOption = TimeframeOption.thisMonth;
  int _selectedBarIndex = 0;
  bool _userSelectedBar = false;
  bool _sortDescending = true;
  bool _showTwelveMonths = false;
  DateTime? _selectedPulseMonth;
  DateTime _customMonth = normalizeCalendarMonth(DateTime.now());

  List<TimeframeConfig> _getTimeframeConfigs() {
    final now = DateTime.now();
    final thisMonthName = DateFormat('MMM').format(now);
    final lastMonthDate = DateTime(now.year, now.month - 1, 1);
    final lastMonthName = DateFormat('MMM').format(lastMonthDate);
    final thisYear = now.year.toString();

    return [
      TimeframeConfig(
        option: TimeframeOption.thisMonth,
        label: 'This Month ($thisMonthName)',
        cardTitle: 'TOTAL SPENT THIS MONTH',
        startDate: DateTime(now.year, now.month, 1),
        endDate: DateTime(now.year, now.month + 1, 1),
      ),
      TimeframeConfig(
        option: TimeframeOption.lastMonth,
        label: 'Last Month ($lastMonthName)',
        cardTitle: 'TOTAL SPENT LAST MONTH',
        startDate: DateTime(now.year, now.month - 1, 1),
        endDate: DateTime(now.year, now.month, 1),
      ),
      TimeframeConfig(
        option: TimeframeOption.yearly,
        label: 'Yearly ($thisYear)',
        cardTitle: 'TOTAL SPENT IN $thisYear',
        startDate: DateTime(now.year, 1, 1),
        endDate: DateTime(now.year + 1, 1, 1),
      ),
      const TimeframeConfig(
        option: TimeframeOption.allTime,
        label: 'All Time',
        cardTitle: 'TOTAL SPENT ALL TIME',
        startDate: null,
        endDate: null,
      ),
    ];
  }

  TimeframeConfig _resolveCurrentConfig(List<TimeframeConfig> configs) {
    if (_selectedOption == TimeframeOption.specificMonth) {
      final monthLabel = DateFormat('MMM yyyy').format(_customMonth);
      return TimeframeConfig(
        option: TimeframeOption.specificMonth,
        label: monthLabel,
        cardTitle: 'TOTAL SPENT IN ${monthLabel.toUpperCase()}',
        startDate: DateTime(_customMonth.year, _customMonth.month, 1),
        endDate: DateTime(_customMonth.year, _customMonth.month + 1, 1),
      );
    }
    return configs.firstWhere(
      (c) => c.option == _selectedOption,
      orElse: () => configs.first,
    );
  }

  void _showTimeframeMenu(
    List<TimeframeConfig> configs,
    TransactionProvider provider,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColor.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final isSpecific = _selectedOption == TimeframeOption.specificMonth;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColor.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ...configs.map((cfg) => _buildTimeframeTile(cfg)),
                ListTile(
                  key: const Key('timeframe_option_specificMonth'),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final picked = await MonthPickerSheet.show(
                      context,
                      selectedMonth: isSpecific
                          ? _customMonth
                          : normalizeCalendarMonth(DateTime.now()),
                      transactions: provider.transactions,
                      allowAllTime: false,
                    );
                    if (picked != null && picked.month != null && mounted) {
                      setState(() {
                        _customMonth = normalizeCalendarMonth(picked.month!);
                        _selectedOption = TimeframeOption.specificMonth;
                        _selectedPulseMonth = _customMonth;
                        _selectedBarIndex = 0;
                        _userSelectedBar = false;
                      });
                    }
                  },
                  title: Text(
                    isSpecific
                        ? 'Month: ${DateFormat('MMMM yyyy').format(_customMonth)}'
                        : 'Pick Specific Month...',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: isSpecific ? FontWeight.w600 : FontWeight.w500,
                      color: isSpecific ? AppColor.primary : AppColor.onSurface,
                    ),
                  ),
                  trailing: Icon(
                    Icons.calendar_month_rounded,
                    color: isSpecific
                        ? AppColor.primary
                        : AppColor.onSurfaceVariant,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTimeframeTile(TimeframeConfig config) {
    final isSelected = _selectedOption == config.option;
    return ListTile(
      key: Key('timeframe_option_${config.option.name}'),
      onTap: () {
        setState(() {
          _selectedOption = config.option;
          _selectedBarIndex = 0;
          _userSelectedBar = false;
          if (config.option == TimeframeOption.lastMonth) {
            final now = DateTime.now();
            _selectedPulseMonth = DateTime(now.year, now.month - 1, 1);
          } else {
            _selectedPulseMonth = null;
          }
        });
        Navigator.pop(context);
      },
      title: Text(
        config.label,
        style: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          color: isSelected ? AppColor.primary : AppColor.onSurface,
        ),
      ),
      trailing: isSelected
          ? const Icon(Icons.check_circle_rounded, color: AppColor.primary, size: 20)
          : null,
    );
  }

  String _calculateDailyAverage(
    double totalSpent,
    TimeframeOption option,
    List<Transaction> txns,
  ) {
    if (totalSpent <= 0) return '${CurrencyFormatter.symbol}0 / day avg';
    final now = DateTime.now();
    int days = 1;
    switch (option) {
      case TimeframeOption.thisMonth:
        days = now.day.clamp(1, 31);
        break;
      case TimeframeOption.lastMonth:
        days = DateTime(now.year, now.month, 0).day;
        break;
      case TimeframeOption.yearly:
        days = (now.difference(DateTime(now.year, 1, 1)).inDays + 1).clamp(1, 366);
        break;
      case TimeframeOption.allTime:
        if (txns.isEmpty) {
          days = 1;
        } else {
          final earliest = txns
              .map((t) => t.date)
              .reduce((a, b) => a.isBefore(b) ? a : b);
          final startDay = DateTime(earliest.year, earliest.month, earliest.day);
          final today = DateTime(now.year, now.month, now.day);
          days = (today.difference(startDay).inDays + 1).clamp(1, 36500);
        }
        break;
      case TimeframeOption.specificMonth:
        if (_customMonth.year == now.year && _customMonth.month == now.month) {
          days = now.day.clamp(1, 31);
        } else {
          days = DateTime(_customMonth.year, _customMonth.month + 1, 0).day;
        }
        break;
    }
    final avg = (totalSpent / days).round();
    return '${CurrencyFormatter.symbol}$avg / day avg';
  }

  @override
  Widget build(BuildContext context) {
    final configs = _getTimeframeConfigs();
    final currentConfig = _resolveCurrentConfig(configs);

    return Scaffold(
      backgroundColor: AppTheme.canvasColor(context),
      body: Stack(
        children: [
          // Ambient Glow Field
          Positioned(
            top: 20,
            left: MediaQuery.of(context).size.width / 2 - 140,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColor.primary.withValues(alpha: 0.10),
              ),
            ),
          ),

          SafeArea(
            bottom: false,
            child: Consumer<TransactionProvider>(
              builder: (context, provider, child) {
                final txns = provider.getExpensesForTimeframe(
                  startDate: currentConfig.startDate,
                  endDate: currentConfig.endDate,
                );
                final totalSpent = txns.fold<double>(0.0, (sum, tx) => sum + tx.amount);
                final categories = provider.getCategoryBreakdown(
                  startDate: currentConfig.startDate,
                  endDate: currentConfig.endDate,
                );

                if (categories.isNotEmpty) {
                  if (_selectedBarIndex >= categories.length) {
                    _selectedBarIndex = 0;
                  }
                  // Auto-select highest spending bar initially unless the user tapped a specific pillar
                  if (!_userSelectedBar &&
                      (categories[_selectedBarIndex]['amount'] as double) <= 0) {
                    int topIdx = -1;
                    double maxAmt = 0;
                    for (int i = 0; i < categories.length; i++) {
                      final a = categories[i]['amount'] as double;
                      if (a > maxAmt) {
                        maxAmt = a;
                        topIdx = i;
                      }
                    }
                    if (topIdx != -1) {
                      _selectedBarIndex = topIdx;
                    }
                  }
                }

                return CustomScrollView(
                  slivers: [
                    // Top Header
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        child: _buildTopHeader(context),
                      ),
                    ),

                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverList.list(
                        children: [
                          const SizedBox(height: 12),
                          // Header Title & Timeframe Selector
                          _buildTitleRow(currentConfig, configs, provider),
                          const SizedBox(height: 20),

                          // Spending Hero Metric Card
                          _buildHeroMetricCard(totalSpent, currentConfig, txns),
                          const SizedBox(height: 20),

                          // Interactive 5-Bar Vertical Distribution Chart
                          _buildBarChartCard(categories, totalSpent),
                          const SizedBox(height: 20),

                          // Months Graph (6M / 12M Spending Trend)
                          _buildMonthsGraphCard(provider),
                          const SizedBox(height: 20),

                          // Month-over-Month Pulse Overview Card
                          _buildMonthOverMonthPulseCard(provider),
                          const SizedBox(height: 24),

                          // Top Spending Categories Breakdown
                          _buildTopCategoriesHeader(),
                          const SizedBox(height: 12),
                          _buildCategoryList(categories, totalSpent),
                          if (provider.transactions.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    ExportHelper.showExportOptions(context, provider),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: AppColor.outlineVariant.withValues(alpha: 0.45),
                                  ),
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  backgroundColor: AppColor.surfaceContainerHigh,
                                ),
                                icon: const Icon(
                                  Icons.download_rounded,
                                  color: AppColor.primary,
                                  size: 18,
                                ),
                                label: Text(
                                  'Export Analytics Report',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColor.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 120), // Spacing for floating navbar
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColor.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.5)),
                ),
                child: const Center(
                  child: Icon(Icons.analytics_rounded, color: AppColor.primary, size: 20),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Spending Analytics',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColor.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const UserAvatar(),
      ],
    );
  }

  Widget _buildTitleRow(
    TimeframeConfig currentConfig,
    List<TimeframeConfig> configs,
    TransactionProvider provider,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'INTELLIGENCE',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColor.primary,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                'Spending Analytics',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColor.onSurface,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          key: const Key('stats_timeframe_selector'),
          onTap: () => _showTimeframeMenu(configs, provider),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: AppColor.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  currentConfig.label,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColor.onSurface,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.expand_more_rounded, size: 16, color: AppColor.primary),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroMetricCard(
    double totalSpent,
    TimeframeConfig config,
    List<Transaction> txns,
  ) {
    final dailyAvg = _calculateDailyAverage(totalSpent, config.option, txns);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColor.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  config.cardTitle,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColor.onSurfaceVariant,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.insights_rounded, color: AppColor.primary, size: 20),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            CurrencyFormatter.format(totalSpent),
            style: GoogleFonts.outfit(
              fontSize: 34,
              fontWeight: FontWeight.w700,
              color: AppColor.onSurface,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (totalSpent > 0 ? AppColor.secondaryContainer : AppColor.surfaceContainer).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      totalSpent > 0 ? Icons.trending_flat_rounded : Icons.info_outline_rounded,
                      color: totalSpent > 0 ? AppColor.secondary : AppColor.outline,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      totalSpent > 0 ? 'Active Outflow' : 'No outflow recorded',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: totalSpent > 0 ? AppColor.secondary : AppColor.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColor.surfaceContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.calendar_today_rounded, color: AppColor.outline, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      dailyAvg,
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
        ],
      ),
    );
  }

  String _formatCompactCurrency(double amount) {
    final sym = CurrencyFormatter.symbol;
    if (amount <= 0) return '${sym}0';
    if (amount >= 1000000) {
      final val = amount / 1000000;
      return '$sym${val >= 10 || val % 1 == 0 ? val.toStringAsFixed(0) : val.toStringAsFixed(1)}M';
    }
    if (amount >= 1000) {
      final val = amount / 1000;
      return '$sym${val >= 10 || val % 1 == 0 ? val.toStringAsFixed(0) : val.toStringAsFixed(1)}k';
    }
    return '$sym${amount.round()}';
  }

  Widget _buildMonthsGraphCard(TransactionProvider provider) {
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month, 1);
    final monthCount = _showTwelveMonths ? 12 : 6;
    final history = provider.getMonthlySpendingHistory(
      monthCount: monthCount,
      referenceDate: now,
    );

    final activeMonth = _selectedPulseMonth ?? currentMonth;
    final hasAnySpend = history.any((point) => point.totalSpent > 0);
    final maxSpend = history.fold<double>(
      0.0,
      (maxVal, point) => math.max(maxVal, point.totalSpent),
    );
    final windowTotal = history.fold<double>(
      0.0,
      (sum, point) => sum + point.totalSpent,
    );
    final peakPoint = hasAnySpend
        ? history.reduce((a, b) => b.totalSpent > a.totalSpent ? b : a)
        : history.last;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColor.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Monthly Spending',
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColor.onSurface,
                      ),
                    ),
                    Text(
                      hasAnySpend
                          ? 'Tap a month bar to inspect pulse'
                          : 'Last $monthCount months outflow',
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColor.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColor.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppColor.outlineVariant.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildMonthRangeToggle(
                      label: '6M',
                      isSelected: !_showTwelveMonths,
                      onTap: () {
                        if (!_showTwelveMonths) return;
                        setState(() {
                          _showTwelveMonths = false;
                          final sixMonthStart = DateTime(now.year, now.month - 5, 1);
                          if (_selectedPulseMonth != null &&
                              _selectedPulseMonth!.isBefore(sixMonthStart)) {
                            _selectedPulseMonth = null;
                          }
                        });
                      },
                    ),
                    _buildMonthRangeToggle(
                      label: '12M',
                      isSelected: _showTwelveMonths,
                      onTap: () {
                        if (_showTwelveMonths) return;
                        setState(() => _showTwelveMonths = true);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!hasAnySpend) ...[
            const SizedBox(height: 22),
            Center(
              child: Column(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColor.surfaceContainerHighest,
                    ),
                    child: const Icon(
                      Icons.calendar_view_month_rounded,
                      color: AppColor.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No Monthly Spending Data',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColor.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Monthly pillars will appear once you record expenses over time.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColor.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
          ] else ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColor.surfaceContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${monthCount}M Total: ${CurrencyFormatter.format(windowTotal)}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColor.onSurface,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColor.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Peak: ${DateFormat('MMM').format(peakPoint.month)} (${_formatCompactCurrency(peakPoint.totalSpent)})',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColor.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 180,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Y-axis currency scale
                  SizedBox(
                    width: 44,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 28, bottom: 28),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _formatCompactCurrency(maxSpend),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              color: AppColor.outline,
                            ),
                          ),
                          Text(
                            _formatCompactCurrency(maxSpend / 2),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              color: AppColor.outline,
                            ),
                          ),
                          Text(
                            _formatCompactCurrency(0),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              color: AppColor.outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Stack(
                      children: [
                        // Horizontal reference gridlines
                        Positioned.fill(
                          top: 32,
                          bottom: 32,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: List.generate(
                              3,
                              (_) => Container(
                                height: 1,
                                color: AppColor.outlineVariant.withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                        ),
                        // Month columns
                        if (_showTwelveMonths)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            reverse: true,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: history.map((point) {
                                return SizedBox(
                                  width: 44,
                                  child: _buildMonthBarColumn(
                                    point: point,
                                    activeMonth: activeMonth,
                                    maxSpend: maxSpend,
                                  ),
                                );
                              }).toList(),
                            ),
                          )
                        else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: history.map((point) {
                              return Expanded(
                                child: _buildMonthBarColumn(
                                  point: point,
                                  activeMonth: activeMonth,
                                  maxSpend: maxSpend,
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMonthRangeToggle({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppColor.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isSelected ? AppColor.onPrimary : AppColor.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildMonthBarColumn({
    required MonthlySpendPoint point,
    required DateTime activeMonth,
    required double maxSpend,
  }) {
    final hasAmount = point.totalSpent > 0;
    final isSelected = point.month.year == activeMonth.year &&
        point.month.month == activeMonth.month;
    final ratio = maxSpend > 0 ? (point.totalSpent / maxSpend).clamp(0.0, 1.0) : 0.0;
    final barHeight = hasAmount ? (102 * ratio + 14).clamp(14.0, 116.0) : 4.0;
    final monthLabel = DateFormat('MMM').format(point.month);

    return GestureDetector(
      key: Key('month_bar_${point.month.year}_${point.month.month}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selectedPulseMonth = point.month),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(
            height: 26,
            child: Center(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: isSelected ? 1.0 : 0.0,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: hasAmount
                          ? AppColor.primaryContainer
                          : AppColor.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: hasAmount
                          ? [
                              BoxShadow(
                                color: AppColor.primary.withValues(alpha: 0.35),
                                blurRadius: 8,
                              ),
                            ]
                          : null,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        CurrencyFormatter.format(point.totalSpent),
                        style: GoogleFonts.inter(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: hasAmount
                              ? AppColor.onPrimary
                              : AppColor.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            width: _showTwelveMonths ? 22 : 24,
            height: barHeight,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
              gradient: hasAmount
                  ? LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: isSelected
                          ? [
                              AppColor.primaryContainer,
                              AppColor.primary,
                              AppColor.secondary,
                            ]
                          : [
                              AppColor.surfaceContainerHighest,
                              AppColor.primary.withValues(alpha: 0.45),
                            ],
                    )
                  : null,
              color: hasAmount
                  ? null
                  : (isSelected
                      ? AppColor.primary.withValues(alpha: 0.4)
                      : AppColor.surfaceContainerHighest.withValues(alpha: 0.5)),
              boxShadow: (isSelected && hasAmount)
                  ? [
                      BoxShadow(
                        color: AppColor.primary.withValues(alpha: 0.45),
                        blurRadius: 12,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 24,
            child: Text(
              monthLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? AppColor.primary : AppColor.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthOverMonthPulseCard(TransactionProvider provider) {
    final now = DateTime.now();
    final currentCalendarMonth = DateTime(now.year, now.month, 1);
    final selectedMonth = _selectedPulseMonth ?? currentCalendarMonth;
    final isCurrentCalendarMonth = selectedMonth.year == currentCalendarMonth.year &&
        selectedMonth.month == currentCalendarMonth.month;
    final referenceDate = isCurrentCalendarMonth
        ? now
        : DateTime(selectedMonth.year, selectedMonth.month + 1, 0);

    final pulse = provider.getMonthlySpendingPulse(referenceDate: referenceDate);
    final thisMonthShort = DateFormat('MMM').format(pulse.currentMonth);
    final lastMonthShort = DateFormat('MMM').format(pulse.previousMonth);
    final currentCalendarShort = DateFormat('MMM').format(currentCalendarMonth);

    final hasAnySpend = pulse.thisMonthSpent > 0 || pulse.lastMonthSpent > 0;
    final delta = pulse.delta;
    final bool isHigherSpend = pulse.changePercent != null && delta > 0.005;
    final bool isLowerSpend = pulse.changePercent != null && delta < -0.005;

    final String statusLabel;
    final Color statusColor;
    final IconData statusIcon;

    if (!hasAnySpend) {
      statusLabel = 'No Spend Yet';
      statusColor = AppColor.onSurfaceVariant;
      statusIcon = Icons.pause_circle_outline_rounded;
    } else if (pulse.changePercent == null) {
      statusLabel = 'First Month';
      statusColor = AppColor.secondary;
      statusIcon = Icons.auto_awesome_rounded;
    } else if (isHigherSpend) {
      final absPct = pulse.changePercent!.abs();
      final pctText = absPct < 1 ? absPct.toStringAsFixed(1) : '${absPct.round()}';
      statusLabel = '+$pctText% vs $lastMonthShort';
      statusColor = AppColor.tertiary;
      statusIcon = Icons.north_east_rounded;
    } else if (isLowerSpend) {
      final absPct = pulse.changePercent!.abs();
      final pctText = absPct < 1 ? absPct.toStringAsFixed(1) : '${absPct.round()}';
      statusLabel = '-$pctText% vs $lastMonthShort';
      statusColor = AppColor.primary;
      statusIcon = Icons.south_east_rounded;
    } else {
      statusLabel = 'Even Pace';
      statusColor = AppColor.secondary;
      statusIcon = Icons.horizontal_rule_rounded;
    }

    final thisMonthStr = CurrencyFormatter.format(pulse.thisMonthSpent);
    final lastMonthStr = CurrencyFormatter.format(pulse.lastMonthSpent);
    final deltaAbsStr = CurrencyFormatter.format(delta.abs());
    final dailyAvgStr = CurrencyFormatter.format(pulse.dailyAverage.roundToDouble());

    final String deltaDescription;
    final Color deltaDescriptionColor;
    if (!hasAnySpend) {
      deltaDescription = 'Add an expense to track monthly pace';
      deltaDescriptionColor = AppColor.onSurfaceVariant;
    } else if (pulse.lastMonthSpent <= 0) {
      deltaDescription = 'No expenses recorded in $lastMonthShort';
      deltaDescriptionColor = AppColor.secondary;
    } else if (isHigherSpend) {
      deltaDescription = '+$deltaAbsStr more than $lastMonthShort';
      deltaDescriptionColor = AppColor.tertiary;
    } else if (isLowerSpend) {
      deltaDescription = '$deltaAbsStr less than $lastMonthShort';
      deltaDescriptionColor = AppColor.primary;
    } else {
      deltaDescription = 'Matching $lastMonthShort spend ($lastMonthStr)';
      deltaDescriptionColor = AppColor.secondary;
    }

    final maxSpend = math.max(pulse.thisMonthSpent, pulse.lastMonthSpent);
    final thisMonthRatio =
        maxSpend > 0 ? (pulse.thisMonthSpent / maxSpend).clamp(0.0, 1.0) : 0.0;
    final lastMonthRatio =
        maxSpend > 0 ? (pulse.lastMonthSpent / maxSpend).clamp(0.0, 1.0) : 0.0;

    final primaryBarLabel = isCurrentCalendarMonth
        ? 'This Month ($thisMonthShort)'
        : DateFormat('MMM yyyy').format(pulse.currentMonth);
    final secondaryBarLabel = isCurrentCalendarMonth
        ? 'Last Month ($lastMonthShort)'
        : DateFormat('MMM yyyy').format(pulse.previousMonth);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColor.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColor.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.insights_rounded,
                        color: AppColor.primary,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MONTH-OVER-MONTH PULSE',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColor.onSurfaceVariant,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            '$thisMonthShort vs $lastMonthShort Spending',
                            style: GoogleFonts.outfit(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColor.onSurface,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, color: statusColor, size: 13),
                    const SizedBox(width: 4),
                    Text(
                      statusLabel,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (!isCurrentCalendarMonth) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: () => setState(() => _selectedPulseMonth = null),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColor.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AppColor.outlineVariant.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.refresh_rounded,
                        size: 12,
                        color: AppColor.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Back to $currentCalendarShort',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColor.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 18),

          // Monthly Pace & Side-by-Side Comparison Bars
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColor.surfaceContainer.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${thisMonthShort.toUpperCase()} TOTAL SPEND',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColor.onSurfaceVariant,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    thisMonthStr,
                    style: GoogleFonts.outfit(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: isHigherSpend ? AppColor.tertiary : AppColor.primary,
                      height: 1.15,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  deltaDescription,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: deltaDescriptionColor,
                  ),
                ),
                const SizedBox(height: 16),
                _buildPulseBarRow(
                  label: primaryBarLabel,
                  amountStr: thisMonthStr,
                  ratio: thisMonthRatio,
                  barColor: isHigherSpend ? AppColor.tertiary : AppColor.primary,
                  highlight: true,
                ),
                const SizedBox(height: 10),
                _buildPulseBarRow(
                  label: secondaryBarLabel,
                  amountStr: lastMonthStr,
                  ratio: lastMonthRatio,
                  barColor: AppColor.outline,
                  highlight: false,
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Key Pulse Trio: Daily Avg | Top Category | Month Activity
          Row(
            children: [
              _buildPulseStat(
                title: 'Daily Avg',
                val: dailyAvgStr,
                subtext:
                    'Over ${pulse.elapsedDays} ${pulse.elapsedDays == 1 ? 'day' : 'days'}',
                valColor: AppColor.secondary,
              ),
              const SizedBox(width: 8),
              _buildPulseStat(
                title: 'Top Category',
                val: pulse.topCategory ?? '—',
                subtext: pulse.topCategory != null
                    ? '${pulse.topCategorySharePercent}% of spend'
                    : 'No expenses',
                valColor: pulse.topCategory != null
                    ? AppColor.primary
                    : AppColor.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              _buildPulseStat(
                title: 'Activity',
                val:
                    '${pulse.thisMonthCount} ${pulse.thisMonthCount == 1 ? 'txn' : 'txns'}',
                subtext: '${pulse.lastMonthCount} in $lastMonthShort',
                valColor: AppColor.onSurface,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPulseBarRow({
    required String label,
    required String amountStr,
    required double ratio,
    required Color barColor,
    required bool highlight,
  }) {
    final effectiveRatio = ratio <= 0 ? 0.0 : ratio.clamp(0.04, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: highlight ? FontWeight.w600 : FontWeight.w500,
                  color: highlight ? AppColor.onSurface : AppColor.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              amountStr,
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                color: highlight ? AppColor.onSurface : AppColor.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          height: 8,
          decoration: BoxDecoration(
            color: AppColor.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: effectiveRatio,
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPulseStat({
    required String title,
    required String val,
    required String subtext,
    required Color valColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColor.surfaceContainerLowest.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 10,
                color: AppColor.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              val,
              style: GoogleFonts.outfit(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: valColor,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              subtext,
              style: GoogleFonts.inter(
                fontSize: 9,
                color: AppColor.outline,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarChartCard(List<Map<String, dynamic>> categories, double totalSpent) {
    if (categories.isEmpty || totalSpent <= 0) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: AppColor.surfaceContainerLow,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColor.surfaceContainerHighest,
              ),
              child: const Icon(
                Icons.bar_chart_rounded,
                color: AppColor.primary,
                size: 24,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No Expense Data Available',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColor.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Visual pillars will appear once you record expenses under Food, Shopping, Travel, Bills, etc.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColor.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColor.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Category Distribution',
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColor.onSurface,
                      ),
                    ),
                    Text(
                      'Tap a pillar to preview expenditure weight',
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColor.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bar_chart_rounded, size: 14, color: AppColor.primary),
                  const SizedBox(width: 4),
                  Text(
                    'SHARE %',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColor.primary,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Interactive 5-Pillar Vertical Chart
          SizedBox(
            height: 220,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(categories.length, (idx) {
                final item = categories[idx];
                final amount = (item['amount'] as double?) ?? 0.0;
                final hasAmount = amount > 0;
                final isSelected = _selectedBarIndex == idx;
                final heightFactor = (item['percentage'] as double).clamp(0.0, 1.0);
                final barHeight = hasAmount ? (115 * heightFactor + 16).clamp(16.0, 135.0) : 4.0;

                return GestureDetector(
                  onTap: () => setState(() {
                    _selectedBarIndex = idx;
                    _userSelectedBar = true;
                  }),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // Active Tooltip Bubble
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 250),
                        opacity: isSelected ? 1.0 : 0.0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: hasAmount ? AppColor.primaryContainer : AppColor.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: hasAmount
                                ? [
                                    BoxShadow(
                                      color: AppColor.primary.withValues(alpha: 0.4),
                                      blurRadius: 8,
                                    ),
                                  ]
                                : null,
                          ),
                          child: Text(
                            '${CurrencyFormatter.symbol}${amount.toStringAsFixed(0)}',
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: hasAmount ? AppColor.onPrimary : AppColor.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),

                      // Bar Rod
                      Container(
                        width: 28,
                        height: barHeight,
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                          gradient: hasAmount
                              ? LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: isSelected
                                      ? [
                                          AppColor.primaryContainer,
                                          AppColor.primary,
                                          AppColor.secondary,
                                        ]
                                      : [
                                          AppColor.surfaceContainerHighest,
                                          item['color'] as Color,
                                        ],
                                )
                              : null,
                          color: hasAmount
                              ? null
                              : (isSelected
                                  ? AppColor.primary.withValues(alpha: 0.4)
                                  : AppColor.surfaceContainerHighest.withValues(alpha: 0.5)),
                          boxShadow: (isSelected && hasAmount)
                              ? [
                                  BoxShadow(
                                    color: AppColor.primary.withValues(alpha: 0.5),
                                    blurRadius: 12,
                                  ),
                                ]
                              : null,
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Emoji and Label
                      Text(item['emoji'] as String, style: const TextStyle(fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(
                        item['label'] as String,
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? AppColor.primary : AppColor.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopCategoriesHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            'Top Categories',
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColor.onSurface,
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: () => setState(() => _sortDescending = !_sortDescending),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _sortDescending ? 'Highest First' : 'Lowest First',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColor.primary,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.sort_rounded, color: AppColor.primary, size: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryList(List<Map<String, dynamic>> categories, double totalSpent) {
    final activeCategories = categories.where((item) => (item['amount'] as double) > 0).toList()
      ..sort((a, b) => _sortDescending
          ? (b['amount'] as double).compareTo(a['amount'] as double)
          : (a['amount'] as double).compareTo(b['amount'] as double));

    if (activeCategories.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColor.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.25)),
        ),
        child: Center(
          child: Text(
            'No categorized expenses for this period.',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColor.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Column(
      children: activeCategories.map((item) {
        final amount = item['amount'] as double;
        final percentage = totalSpent > 0 ? (amount / totalSpent).clamp(0.01, 1.0) : 0.0;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColor.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.25)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColor.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(item['emoji'] as String, style: const TextStyle(fontSize: 20)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['fullLabel'] as String,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColor.onSurface,
                                ),
                              ),
                              Text(
                                item['subtext'] as String,
                                overflow: TextOverflow.ellipsis,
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
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        CurrencyFormatter.format(amount),
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColor.onSurface,
                        ),
                      ),
                      Text(
                        item['impact'] as String,
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColor.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Progress bar
              Container(
                height: 6,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColor.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: percentage,
                  child: Container(
                    decoration: BoxDecoration(
                      color: item['color'] as Color,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
