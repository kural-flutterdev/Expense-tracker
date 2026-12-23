import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/transaction.dart';
import '../utilities/app_colors.dart';
import '../utilities/currency_formatter.dart';
import '../utilities/transaction_provider.dart';
import '../widgets/user_avatar.dart';

enum TimeframeOption {
  thisMonth,
  lastMonth,
  yearly,
  allTime,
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

  void _showTimeframeMenu(List<TimeframeConfig> configs) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColor.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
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
      onTap: () {
        setState(() {
          _selectedOption = config.option;
          _selectedBarIndex = 0;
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
    }
    final avg = (totalSpent / days).round();
    return '${CurrencyFormatter.symbol}$avg / day avg';
  }

  @override
  Widget build(BuildContext context) {
    final configs = _getTimeframeConfigs();
    final currentConfig = configs.firstWhere(
      (c) => c.option == _selectedOption,
      orElse: () => configs.first,
    );

    return Scaffold(
      backgroundColor: AppColor.background,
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
                  // If current selected bar has 0 spend, auto-select highest spending bar
                  if ((categories[_selectedBarIndex]['amount'] as double) <= 0) {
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

                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 12),
                            // Header Title & Timeframe Selector
                            _buildTitleRow(currentConfig, configs),
                            const SizedBox(height: 20),

                            // Spending Hero Metric Card
                            _buildHeroMetricCard(totalSpent, currentConfig, txns),
                            const SizedBox(height: 20),

                            // Interactive 5-Bar Vertical Distribution Chart
                            _buildBarChartCard(categories, totalSpent),
                            const SizedBox(height: 24),

                            // Top Spending Categories Breakdown
                            _buildTopCategoriesHeader(),
                            const SizedBox(height: 12),
                            _buildCategoryList(categories, totalSpent),
                            const SizedBox(height: 120), // Spacing for floating navbar
                          ],
                        ),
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
        Row(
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
            Text(
              'Spending Analytics',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColor.onSurface,
              ),
            ),
          ],
        ),
        const UserAvatar(),
      ],
    );
  }

  Widget _buildTitleRow(TimeframeConfig currentConfig, List<TimeframeConfig> configs) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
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
              style: GoogleFonts.outfit(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColor.onSurface,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        InkWell(
          onTap: () => _showTimeframeMenu(configs),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: AppColor.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.3)),
            ),
            child: Row(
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
              Text(
                config.cardTitle,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColor.onSurfaceVariant,
                  letterSpacing: 0.8,
                ),
              ),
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Category Distribution',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColor.onSurface,
                    ),
                  ),
                  Text(
                    'Tap a pillar to preview expenditure weight',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppColor.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              Row(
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
                  onTap: () => setState(() => _selectedBarIndex = idx),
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
        Text(
          'Top Categories',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColor.onSurface,
          ),
        ),
        Row(
          children: [
            Text(
              'Sort by Value',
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
      ],
    );
  }

  Widget _buildCategoryList(List<Map<String, dynamic>> categories, double totalSpent) {
    final activeCategories = categories.where((item) => (item['amount'] as double) > 0).toList()
      ..sort((a, b) => (b['amount'] as double).compareTo(a['amount'] as double));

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
                  Row(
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
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['fullLabel'] as String,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColor.onSurface,
                            ),
                          ),
                          Text(
                            item['subtext'] as String,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: AppColor.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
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
