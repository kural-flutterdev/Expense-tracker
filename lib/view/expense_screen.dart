import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/transaction.dart';
import '../models/transaction_type.dart';
import '../utilities/app_colors.dart';
import '../utilities/app_theme.dart';
import '../utilities/currency_formatter.dart';
import '../utilities/export_helper.dart';
import '../utilities/transaction_provider.dart';
import '../widgets/month_filter_widgets.dart';
import '../widgets/user_avatar.dart';
import 'add_transaction_screen.dart';

enum LedgerTimeFilter { all, weekly, monthly, custom }

class ExpenseScreen extends StatefulWidget {
  const ExpenseScreen({super.key});

  @override
  State<ExpenseScreen> createState() => ExpenseScreenState();
}

class ExpenseScreenState extends State<ExpenseScreen> {
  final TextEditingController _searchController = TextEditingController();
  LedgerTimeFilter _timeFilter = LedgerTimeFilter.all;
  TransactionType? _typeFilter = TransactionType.expense; // default Expenses only
  DateTimeRange? _customRange;
  DateTime _selectedMonth = normalizeCalendarMonth(DateTime.now());

  void filterByMonth(DateTime month, {bool showAllFlows = false}) {
    if (!mounted) return;
    setState(() {
      _timeFilter = LedgerTimeFilter.monthly;
      _selectedMonth = normalizeCalendarMonth(month);
      if (showAllFlows) {
        _typeFilter = null;
      }
    });
  }

  DateTime _resolveMaxSelectableMonth(
    DateTime currentMonth,
    List<Transaction> transactions,
  ) {
    DateTime maxMonth = currentMonth;
    for (final tx in transactions) {
      final m = normalizeCalendarMonth(tx.date);
      if (m.isAfter(maxMonth)) {
        maxMonth = m;
      }
    }
    return maxMonth;
  }

  Future<void> _pickMonth(TransactionProvider provider) async {
    final result = await MonthPickerSheet.show(
      context,
      selectedMonth: _timeFilter == LedgerTimeFilter.monthly
          ? _selectedMonth
          : null,
      transactions: provider.transactions,
      allowAllTime: true,
    );
    if (result == null || !mounted) return;
    setState(() {
      if (result.isAllTime) {
        _timeFilter = LedgerTimeFilter.all;
      } else if (result.month != null) {
        _selectedMonth = normalizeCalendarMonth(result.month!);
        _timeFilter = LedgerTimeFilter.monthly;
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final initial = _customRange ??
        DateTimeRange(
          start: DateTime(now.year, now.month, 1),
          end: DateTime(now.year, now.month, now.day),
        );

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: initial,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColor.primary,
              onPrimary: AppColor.onPrimary,
              surface: AppColor.surfaceContainer,
              onSurface: AppColor.onSurface,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _timeFilter = LedgerTimeFilter.custom;
      });
    }
  }

  List<Transaction> _filterTransactions(List<Transaction> allTxns) {
    var result = List<Transaction>.from(allTxns);

    // 1. Type Filter
    if (_typeFilter != null) {
      result = result.where((tx) => tx.type == _typeFilter).toList();
    }

    // 2. Time Filter
    final now = DateTime.now();
    if (_timeFilter == LedgerTimeFilter.weekly) {
      final weekStart =
          DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
      result = result.where((tx) => !tx.date.isBefore(weekStart)).toList();
    } else if (_timeFilter == LedgerTimeFilter.monthly) {
      result = result
          .where((tx) =>
              tx.date.year == _selectedMonth.year &&
              tx.date.month == _selectedMonth.month)
          .toList();
    } else if (_timeFilter == LedgerTimeFilter.custom && _customRange != null) {
      final start = DateTime(
        _customRange!.start.year,
        _customRange!.start.month,
        _customRange!.start.day,
      );
      final endExclusive = DateTime(
        _customRange!.end.year,
        _customRange!.end.month,
        _customRange!.end.day + 1,
      );
      result = result
          .where((tx) => !tx.date.isBefore(start) && tx.date.isBefore(endExclusive))
          .toList();
    }

    // 3. Search query
    final query = _searchController.text.trim().toLowerCase();
    if (query.isNotEmpty) {
      result = result.where((tx) {
        final matchesTitle = tx.title.toLowerCase().contains(query);
        final matchesCategory = tx.categoryLabel.toLowerCase().contains(query);
        final matchesAmount = tx.amount.toString().contains(query);
        final matchesPayment = tx.paymentType.name.toLowerCase().contains(query);
        final matchesNotes = tx.notes?.toLowerCase().contains(query) ?? false;
        return matchesTitle ||
            matchesCategory ||
            matchesAmount ||
            matchesPayment ||
            matchesNotes;
      }).toList();
    }

    return result;
  }

  Map<DateTime, List<Transaction>> _groupByDate(List<Transaction> txns) {
    final Map<DateTime, List<Transaction>> groups = {};
    for (var tx in txns) {
      final d = DateTime(tx.date.year, tx.date.month, tx.date.day);
      if (!groups.containsKey(d)) {
        groups[d] = [];
      }
      groups[d]!.add(tx);
    }
    return groups;
  }

  String _formatGroupDate(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    if (d == today) {
      return 'Today • ${DateFormat('d MMM y').format(d)}';
    } else if (d == yesterday) {
      return 'Yesterday • ${DateFormat('d MMM y').format(d)}';
    } else {
      return DateFormat('d MMM y').format(d);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.canvasColor(context),
      body: Stack(
        children: [
          // Atmospheric Glow
          Positioned(
            top: 40,
            left: MediaQuery.of(context).size.width / 2 - 140,
            child: Container(
              width: 280,
              height: 140,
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
                final filtered = _filterTransactions(provider.transactions);
                final grouped = _groupByDate(filtered);
                final sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

                return CustomScrollView(
                  slivers: [
                    // Top App Header
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        child: _buildTopHeader(context, provider),
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 12),
                            // Search and Filter Hub
                            _buildSearchAndFilters(context, provider),
                            const SizedBox(height: 16),

                            // Monthly Aggregate Summary Strip
                            _buildAggregateSummary(provider),
                            const SizedBox(height: 20),

                            // Chronological Grouped List
                            if (sortedKeys.isNotEmpty) ...[
                              ...sortedKeys.map((dateKey) {
                                final txList = grouped[dateKey]!;
                                final totalForDay = txList.fold<double>(
                                  0.0,
                                  (sum, t) => t.type == TransactionType.expense
                                      ? sum + t.amount
                                      : sum - t.amount,
                                );

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Group Header
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 6,
                                                height: 6,
                                                decoration: const BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: AppColor.primary,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                _formatGroupDate(dateKey),
                                                style: GoogleFonts.inter(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColor.onSurface,
                                                  letterSpacing: 0.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                          Text(
                                            '${totalForDay > 0 ? '-' : (totalForDay < 0 ? '+' : '')}${provider.currencySymbol}${totalForDay.abs().toStringAsFixed(2)}',
                                            style: GoogleFonts.inter(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: totalForDay >= 0
                                                  ? AppColor.tertiary
                                                  : AppColor.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),

                                      // Items in Group
                                      ...txList.map(
                                        (tx) => Padding(
                                          padding: const EdgeInsets.only(bottom: 8),
                                          child: _buildDismissibleTxItem(context, tx, provider),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ] else ...[
                              _buildEmptyState(context),
                            ],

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

  Widget _buildTopHeader(BuildContext context, TransactionProvider provider) {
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
                  child: Icon(Icons.receipt_long_rounded, color: AppColor.primary, size: 20),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Activity Ledger',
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
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.file_download_outlined, color: AppColor.primary),
              onPressed: () => ExportHelper.showExportOptions(context, provider),
              tooltip: 'Export Statement',
            ),
            const UserAvatar(),
          ],
        ),
      ],
    );
  }

  Widget _buildSearchAndFilters(
    BuildContext context,
    TransactionProvider provider,
  ) {
    final currentMonth = normalizeCalendarMonth(DateTime.now());
    final maxMonth = _resolveMaxSelectableMonth(
      currentMonth,
      provider.transactions,
    );
    final canGoNext = _selectedMonth.isBefore(maxMonth);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ARCHIVE',
          style: GoogleFonts.inter(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: AppColor.primary,
            letterSpacing: 1.2,
          ),
        ),
        Text(
          'Activity Ledger',
          style: GoogleFonts.outfit(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: AppColor.onSurface,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),

        // Quick Search Bar
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColor.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, color: AppColor.outline, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _searchController,
                  style: GoogleFonts.inter(fontSize: 13, color: AppColor.onSurface),
                  decoration: InputDecoration(
                    hintText: 'Search merchants, categories, or amounts...',
                    hintStyle: GoogleFonts.inter(fontSize: 13, color: AppColor.outline),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    fillColor: Colors.transparent,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (val) => setState(() {}),
                ),
              ),
              if (_searchController.text.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 16, color: AppColor.outline),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Horizontal Pill Filter Rail
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              _buildFilterChip('All', LedgerTimeFilter.all),
              const SizedBox(width: 8),
              _buildFilterChip('Weekly', LedgerTimeFilter.weekly),
              const SizedBox(width: 8),
              _buildFilterChip(
                'Monthly',
                LedgerTimeFilter.monthly,
                onCustomTap: () {
                  if (_timeFilter != LedgerTimeFilter.monthly) {
                    setState(() => _timeFilter = LedgerTimeFilter.monthly);
                  } else {
                    _pickMonth(provider);
                  }
                },
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                _timeFilter == LedgerTimeFilter.custom && _customRange != null
                    ? '${DateFormat('d MMM').format(_customRange!.start)} - ${DateFormat('d MMM').format(_customRange!.end)}'
                    : 'Custom Range',
                LedgerTimeFilter.custom,
                onCustomTap: _pickCustomDateRange,
              ),
              const SizedBox(width: 8),

              // Segmented Type Filter Toggle
              InkWell(
                onTap: () {
                  setState(() {
                    if (_typeFilter == TransactionType.expense) {
                      _typeFilter = TransactionType.income;
                    } else if (_typeFilter == TransactionType.income) {
                      _typeFilter = null; // All
                    } else {
                      _typeFilter = TransactionType.expense;
                    }
                  });
                },
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColor.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.tune_rounded, size: 14, color: AppColor.primary),
                      const SizedBox(width: 6),
                      Text(
                        _typeFilter == TransactionType.expense
                            ? 'Expenses Only'
                            : _typeFilter == TransactionType.income
                                ? 'Income Only'
                                : 'All Flows',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColor.onSurface,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColor.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_timeFilter == LedgerTimeFilter.monthly) ...[
          const SizedBox(height: 12),
          MonthNavigatorBar(
            selectedMonth: _selectedMonth,
            currentMonth: currentMonth,
            onPreviousMonth: () => setState(() {
              _selectedMonth =
                  DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1);
            }),
            onNextMonth: canGoNext
                ? () => setState(() {
                      _selectedMonth = DateTime(
                        _selectedMonth.year,
                        _selectedMonth.month + 1,
                        1,
                      );
                    })
                : null,
            onSelectMonthTap: () => _pickMonth(provider),
            onResetToCurrentMonth: () =>
                setState(() => _selectedMonth = currentMonth),
          ),
        ],
      ],
    );
  }

  Widget _buildFilterChip(
    String label,
    LedgerTimeFilter filter, {
    VoidCallback? onCustomTap,
  }) {
    final isSelected = _timeFilter == filter;
    return InkWell(
      onTap: onCustomTap ?? () => setState(() => _timeFilter = filter),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColor.primary : AppColor.surfaceContainerLow,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected ? AppColor.primary : AppColor.outlineVariant.withValues(alpha: 0.3),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColor.primary.withValues(alpha: 0.3),
                    blurRadius: 10,
                  )
                ]
              : null,
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? AppColor.onPrimary : AppColor.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildAggregateSummary(TransactionProvider provider) {
    final now = DateTime.now();
    final targetMonth = _timeFilter == LedgerTimeFilter.monthly
        ? _selectedMonth
        : normalizeCalendarMonth(now);
    final monthName = targetMonth.year == now.year
        ? DateFormat('MMMM').format(targetMonth)
        : DateFormat('MMM yyyy').format(targetMonth);
    final thisMonthStart = DateTime(targetMonth.year, targetMonth.month, 1);
    final thisMonthEnd = DateTime(targetMonth.year, targetMonth.month + 1, 1);
    final lastMonthStart = DateTime(targetMonth.year, targetMonth.month - 1, 1);
    final lastMonthEnd = DateTime(targetMonth.year, targetMonth.month, 1);

    final thisMonthTxns = provider.transactions
        .where((tx) =>
            !tx.date.isBefore(thisMonthStart) && tx.date.isBefore(thisMonthEnd))
        .toList();
    final count = thisMonthTxns.length;
    final spent = provider.getExpenseForMonth(targetMonth);
    final lastMonthSpent = provider
        .getExpensesForTimeframe(
          startDate: lastMonthStart,
          endDate: lastMonthEnd,
        )
        .fold<double>(0.0, (s, t) => s + t.amount);
    final lastMonthName = DateFormat('MMM').format(lastMonthStart);

    final IconData trendIcon;
    final Color trendColor;
    final String trendLabel;

    if (lastMonthSpent > 0) {
      final changePct = ((spent - lastMonthSpent) / lastMonthSpent) * 100;
      final isUp = changePct > 0;
      trendIcon = changePct == 0
          ? Icons.trending_flat_rounded
          : (isUp ? Icons.north_east_rounded : Icons.south_east_rounded);
      trendColor = isUp ? AppColor.tertiary : AppColor.primary;
      trendLabel =
          '${changePct > 0 ? '+' : ''}${changePct.toStringAsFixed(0)}% vs $lastMonthName';
    } else if (thisMonthTxns.isNotEmpty) {
      trendIcon = Icons.auto_awesome_rounded;
      trendColor = AppColor.primary;
      trendLabel = '${DateFormat('MMM').format(targetMonth)} active';
    } else {
      trendIcon = Icons.info_outline_rounded;
      trendColor = AppColor.onSurfaceVariant;
      trendLabel = 'No activity';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColor.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColor.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.stacked_bar_chart_rounded, color: AppColor.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$monthName Aggregated'.toUpperCase(),
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColor.outline,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              CurrencyFormatter.format(spent),
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColor.tertiary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'spent',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColor.onSurfaceVariant,
                            ),
                          ),
                        ],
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColor.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count ${count == 1 ? 'Txn' : 'Txns'}',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColor.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(trendIcon, color: trendColor, size: 12),
                  const SizedBox(width: 2),
                  Text(
                    trendLabel,
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: trendColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDismissibleTxItem(BuildContext context, Transaction tx, TransactionProvider provider) {
    final isIncome = tx.type == TransactionType.income;

    return Dismissible(
      key: Key(tx.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColor.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.delete_sweep_rounded, color: AppColor.onErrorContainer, size: 22),
            Text(
              'Delete',
              style: GoogleFonts.inter(fontSize: 10, color: AppColor.onErrorContainer),
            ),
          ],
        ),
      ),
      onDismissed: (_) {
        provider.deleteTransaction(tx.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${tx.title} deleted'),
            action: SnackBarAction(
              label: 'Undo',
              textColor: AppColor.primary,
              onPressed: () {
                provider.restoreTransaction(tx);
              },
            ),
          ),
        );
      },
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AddTransactionScreen(existingTransaction: tx),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColor.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColor.surfaceContainerHighest,
                ),
                child: Icon(
                  tx.category.icon,
                  color: isIncome ? AppColor.primary : AppColor.tertiary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tx.title,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColor.onSurface,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          DateFormat('hh:mm a').format(tx.date),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: AppColor.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColor.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            tx.paymentType.name.toUpperCase(),
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: AppColor.outline,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (tx.notes != null && tx.notes!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        tx.notes!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColor.outline,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                '${isIncome ? '+' : '-'}${CurrencyFormatter.format(tx.amount)}',
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isIncome ? AppColor.primary : AppColor.tertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final bool isMonthlyEmpty = _timeFilter == LedgerTimeFilter.monthly &&
        _searchController.text.trim().isEmpty;
    final String monthLabel = DateFormat('MMMM yyyy').format(_selectedMonth);
    final String emptyTitle = isMonthlyEmpty
        ? 'No transactions for $monthLabel'
        : 'No transactions found';
    final String emptySubtitle = isMonthlyEmpty
        ? 'No entries recorded in $monthLabel. Tap below to add one or switch months above.'
        : 'Your activity ledger is fresh. Tap below or scan a receipt to record your first transaction.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: AppColor.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColor.surfaceContainerHighest,
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              color: AppColor.primary,
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            emptyTitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppColor.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            emptySubtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColor.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AddTransactionScreen(),
                ),
              );
            },
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColor.primary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            icon: const Icon(Icons.add_rounded, size: 18, color: AppColor.primary),
            label: Text(
              'Add Transaction',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColor.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
