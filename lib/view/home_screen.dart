import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/transaction.dart';
import '../models/transaction_type.dart';
import '../utilities/app_colors.dart';
import '../utilities/app_theme.dart';
import '../utilities/currency_formatter.dart';
import '../utilities/transaction_provider.dart';
import '../services/auth_service.dart';
import '../widgets/user_avatar.dart';
import 'add_transaction_screen.dart';
import 'main_navigation_screen.dart';
import 'receipt_scanner_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    final user = authService.currentUser;
    final firebaseName = user?.displayName?.trim();
    final savedName = authService.savedUserName?.trim();
    final rawName = (firebaseName != null && firebaseName.isNotEmpty
            ? firebaseName
            : null) ??
        (savedName != null && savedName.isNotEmpty ? savedName : null) ??
        'Guest';
    final userName = rawName.split(' ').first;

    return Scaffold(
      backgroundColor: AppTheme.canvasColor(context),
      body: Stack(
        children: [
          // Ambient Glow Orbs for OLED depth
          Positioned(
            top: 40,
            left: MediaQuery.of(context).size.width / 2 - 160,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColor.primaryContainer.withValues(alpha: 0.10),
              ),
            ),
          ),
          Positioned(
            top: 280,
            right: -60,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColor.secondaryContainer.withValues(alpha: 0.06),
              ),
            ),
          ),

          SafeArea(
            bottom: false,
            child: Consumer<TransactionProvider>(
              builder: (context, provider, child) {
                return CustomScrollView(
                  slivers: [
                    // Sticky / Top Header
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
                            // Greeting & Health Metric
                            _buildGreeting(userName, provider),
                            const SizedBox(height: 20),

                            // Hero Card: Obsidian Titanium Net Balance
                            _buildHeroCard(context, provider),
                            const SizedBox(height: 24),

                            // Quick Action Carousel / Pills
                            _buildQuickActions(context, provider),
                            const SizedBox(height: 20),

                            // Monthly Budget Status Widget
                            _buildBudgetWidget(context, provider),
                            const SizedBox(height: 24),

                            // Recent Transactions Header
                            _buildRecentTransactionsHeader(context),
                            const SizedBox(height: 12),

                            // Transactions List
                            _buildTransactionList(context, provider),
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
                border: Border.all(
                  color: AppColor.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  color: AppColor.primary,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Home Dashboard',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColor.onSurface,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
        const UserAvatar(),
      ],
    );
  }

  int _calculateRealtimeStreak(List<Transaction> transactions) {
    if (transactions.isEmpty) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final uniqueDays = transactions
        .map((t) => DateTime(t.date.year, t.date.month, t.date.day))
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    if (uniqueDays.isEmpty) return 0;

    final latest = uniqueDays.first;
    final diffFromToday = today.difference(latest).inDays;
    if (diffFromToday > 1) {
      return 0;
    }

    int streak = 0;
    DateTime checkDay = latest;
    for (final day in uniqueDays) {
      if (day == checkDay) {
        streak++;
        checkDay = checkDay.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  Widget _buildTrendPill(TransactionProvider provider) {
    if (provider.transactions.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColor.surfaceContainer.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              provider.isSyncing
                  ? Icons.sync_rounded
                  : Icons.check_circle_outline_rounded,
              color: AppColor.primary,
              size: 13,
            ),
            const SizedBox(width: 3),
            Text(
              provider.isSyncing ? 'Syncing...' : 'Fresh account',
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColor.primary,
              ),
            ),
          ],
        ),
      );
    }

    final now = DateTime.now();
    final thisMonthStart = DateTime(now.year, now.month, 1);
    final thisMonthEnd = DateTime(now.year, now.month + 1, 1);
    final lastMonthStart = DateTime(now.year, now.month - 1, 1);
    final lastMonthEnd = DateTime(now.year, now.month, 1);

    final thisMonthSpent = provider
        .getExpensesForTimeframe(startDate: thisMonthStart, endDate: thisMonthEnd)
        .fold<double>(0.0, (s, t) => s + t.amount);

    final lastMonthSpent = provider
        .getExpensesForTimeframe(startDate: lastMonthStart, endDate: lastMonthEnd)
        .fold<double>(0.0, (s, t) => s + t.amount);

    String trendLabel;
    IconData trendIcon;
    Color trendColor;

    if (lastMonthSpent > 0) {
      final changePct = ((thisMonthSpent - lastMonthSpent) / lastMonthSpent) * 100;
      final isUp = changePct >= 0;
      trendLabel = '${isUp ? '+' : ''}${changePct.toStringAsFixed(1)}% vs last mo';
      trendIcon = isUp ? Icons.north_east_rounded : Icons.south_east_rounded;
      trendColor = isUp ? AppColor.secondary : AppColor.primary;
    } else {
      final netRatio = provider.savingsRatio;
      final pct = (netRatio * 100).toInt();
      trendLabel = pct > 0 ? '+$pct% saved' : '${DateFormat('MMM').format(now)} Active';
      trendIcon = Icons.auto_awesome_rounded;
      trendColor = AppColor.primary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColor.surfaceContainer.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(trendIcon, color: trendColor, size: 13),
          const SizedBox(width: 3),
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
    );
  }

  Widget _buildGreeting(String userName, TransactionProvider provider) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  'Welcome back, $userName',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColor.onSurface,
                    letterSpacing: -0.3,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              const Text('👋', style: TextStyle(fontSize: 18)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // Micro Badge / Streak Pill
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColor.surfaceContainerHigh.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: AppColor.outlineVariant.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.bolt_rounded,
                color: AppColor.primary,
                size: 14,
              ),
              const SizedBox(width: 2),
              Text(
                '${_calculateRealtimeStreak(provider.transactions)}d streak',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppColor.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeroCard(BuildContext context, TransactionProvider provider) {
    final hasTxns = provider.transactions.isNotEmpty;
    final balanceVal = hasTxns ? provider.totalBalance : 0.00;
    final incomeVal = hasTxns ? provider.totalIncome : 0.00;
    final expenseVal = hasTxns ? provider.totalExpense : 0.00;

    // Real-time sparkline points based on cumulative balance progression
    final chronological = List<Transaction>.from(provider.transactions)
      ..sort((a, b) => a.date.compareTo(b.date));

    double runningBalance = 0.0;
    final List<double> sparklinePoints = [];
    for (var tx in chronological) {
      if (tx.type == TransactionType.income) {
        runningBalance += tx.amount;
      } else {
        runningBalance -= tx.amount;
      }
      sparklinePoints.add(runningBalance);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColor.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColor.outlineVariant.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.65),
            blurRadius: 36,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Corner Ambient Glow
          Positioned(
            top: -30,
            right: -30,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColor.primary.withValues(alpha: 0.15),
              ),
            ),
          ),
          Positioned(
            bottom: -30,
            left: -30,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColor.secondary.withValues(alpha: 0.10),
              ),
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Label & Trend Pill
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'TOTAL NET BALANCE',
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
                  _buildTrendPill(provider),
                ],
              ),

              const SizedBox(height: 8),

              // Giant Numeric Display
              Text(
                CurrencyFormatter.format(balanceVal),
                style: GoogleFonts.outfit(
                  fontSize: 36,
                  fontWeight: FontWeight.w700,
                  color: AppColor.onSurface,
                  letterSpacing: -1.0,
                ),
              ),

              const SizedBox(height: 12),

              // Mini Sparkline Vector Graphic
              SizedBox(
                height: 36,
                width: double.infinity,
                child: CustomPaint(
                  painter: sparklinePoints.isNotEmpty
                      ? _RealtimeSparklinePainter(
                          points: sparklinePoints,
                          isPositive: balanceVal >= 0,
                        )
                      : _FlatSparklinePainter(),
                ),
              ),

              const SizedBox(height: 16),

              // Income & Expense Frosted Capsules
              Row(
                children: [
                  // Income Capsule
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColor.surfaceContainer.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColor.outlineVariant.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColor.primary.withValues(alpha: 0.15),
                            ),
                            child: const Icon(
                              Icons.arrow_downward_rounded,
                              color: AppColor.primary,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Income',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppColor.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  '+${CurrencyFormatter.format(incomeVal)}',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColor.primary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  // Expense Capsule
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColor.surfaceContainer.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColor.outlineVariant.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColor.tertiaryContainer.withValues(alpha: 0.20),
                            ),
                            child: const Icon(
                              Icons.arrow_upward_rounded,
                              color: AppColor.tertiary,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Expenses',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppColor.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  '-${CurrencyFormatter.format(expenseVal)}',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColor.tertiary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildQuickActions(BuildContext context, TransactionProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'QUICK ACTIONS',
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColor.onSurfaceVariant,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              // 1. Add Expense
              _buildActionPill(
                icon: Icons.add_circle_outline_rounded,
                iconColor: AppColor.primary,
                label: 'Add Expense',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AddTransactionScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(width: 10),

              // 2. Scan Receipt (AI)
              _buildActionPill(
                icon: Icons.document_scanner_rounded,
                iconColor: AppColor.secondaryFixedDim,
                label: 'Scan Receipt',
                badgeText: 'AI',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ReceiptScannerScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(width: 10),

              // 3. Analytics
              _buildActionPill(
                icon: Icons.query_stats_rounded,
                iconColor: AppColor.primary,
                label: 'Analytics',
                onTap: () {
                  // Switch to Stats tab
                  final navState = context.findAncestorStateOfType<MainNavigationScreenState>();
                  navState?.navigateToTab(1);
                },
              ),
              const SizedBox(width: 10),

              // 4. Budget Goals
              _buildActionPill(
                icon: Icons.flag_circle_rounded,
                iconColor: AppColor.tertiary,
                label: 'Budget Goals',
                onTap: () {
                  _showBudgetGoalsSheet(context, provider);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showBudgetGoalsSheet(BuildContext context, TransactionProvider provider) {
    const double minBudget = 1000.0;
    const double maxBudget = 200000.0;
    final controller = TextEditingController(
      text: provider.hasMonthlyBudget ? provider.monthlyBudget.toStringAsFixed(0) : '',
    );
    double sliderValue = provider.hasMonthlyBudget
        ? provider.monthlyBudget.clamp(minBudget, maxBudget)
        : minBudget;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColor.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                top: 16,
                left: 20,
                right: 20,
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
              ),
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
                          color: AppColor.tertiary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.flag_circle_rounded,
                          color: AppColor.tertiary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          'Monthly Budget Target',
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColor.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Configure your monthly expenditure ceiling to receive active AI alerts.',
                    style: GoogleFonts.inter(fontSize: 12, color: AppColor.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  // Budget Seek Bar
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                    decoration: BoxDecoration(
                      color: AppColor.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColor.outlineVariant.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Adjust Target',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColor.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              () {
                                final parsed = double.tryParse(controller.text.trim());
                                if (parsed != null && parsed > 0) {
                                  return '${provider.currencySymbol}${parsed.toStringAsFixed(0)}';
                                }
                                return 'Not set';
                              }(),
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColor.primary,
                              ),
                            ),
                          ],
                        ),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: AppColor.primary,
                            inactiveTrackColor: AppColor.surfaceContainerHighest,
                            thumbColor: AppColor.primary,
                            overlayColor: AppColor.primary.withValues(alpha: 0.2),
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                          ),
                          child: Slider(
                            value: sliderValue,
                            min: minBudget,
                            max: maxBudget,
                            divisions: 199,
                            onChanged: (value) {
                              setModalState(() {
                                sliderValue = value;
                                controller.text = value.toStringAsFixed(0);
                              });
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${provider.currencySymbol}1k',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  color: AppColor.outline,
                                ),
                              ),
                              Text(
                                '${provider.currencySymbol}200k',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  color: AppColor.outline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    onChanged: (text) {
                      final parsed = double.tryParse(text.trim());
                      if (parsed != null) {
                        setModalState(() {
                          sliderValue = parsed.clamp(minBudget, maxBudget);
                        });
                      }
                    },
                    style: GoogleFonts.outfit(
                      color: AppColor.onSurface,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Custom Monthly Budget (${provider.currencySymbol.trim()})',
                      hintText: 'Enter amount',
                      hintStyle: GoogleFonts.inter(
                        color: AppColor.outline.withValues(alpha: 0.5),
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                      labelStyle: GoogleFonts.inter(color: AppColor.onSurfaceVariant),
                      prefixIcon: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Text(
                          provider.currencySymbol.trim(),
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColor.primary),
                        ),
                      ),
                      filled: true,
                      fillColor: AppColor.surfaceContainerHigh,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColor.primary,
                        foregroundColor: AppColor.onPrimary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        final val = double.tryParse(controller.text.trim());
                        if (val != null && val > 0) {
                          provider.setMonthlyBudget(val);
                          Navigator.pop(sheetContext);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColor.surfaceContainerHighest,
                              content: Text(
                                'Monthly budget updated to ${provider.currencySymbol}${val.toStringAsFixed(0)}.',
                                style: GoogleFonts.inter(color: AppColor.onSurface),
                              ),
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Please enter a budget greater than 0.'),
                            ),
                          );
                        }
                      },
                      child: Text(
                        'Save Target',
                        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildActionPill({
    required IconData icon,
    required Color iconColor,
    required String label,
    String? badgeText,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColor.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AppColor.outlineVariant.withValues(alpha: 0.3),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColor.onSurface,
              ),
            ),
            if (badgeText != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColor.primary.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeText,
                  style: GoogleFonts.inter(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: AppColor.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBudgetWidget(BuildContext context, TransactionProvider provider) {
    final hasBudget = provider.hasMonthlyBudget;
    final budget = provider.monthlyBudget;
    final spent = provider.thisMonthExpense;
    final ratio = provider.thisMonthBudgetRatio;
    final percent = (ratio * 100).toInt();

    return InkWell(
      onTap: () => _showBudgetGoalsSheet(context, provider),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColor.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColor.outlineVariant.withValues(alpha: 0.3),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.pie_chart_rounded,
                        color: AppColor.primary,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Monthly Budget',
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColor.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (!hasBudget
                            ? AppColor.surfaceContainerHighest
                            : (percent > 90 ? AppColor.error : AppColor.primary)
                                .withValues(alpha: 0.15)),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    hasBudget ? '$percent% used' : 'Not set',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: !hasBudget
                          ? AppColor.onSurfaceVariant
                          : (percent > 90 ? AppColor.error : AppColor.primary),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Progress Track & Fill
            Container(
              height: 10,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColor.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(999),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor:
                    hasBudget ? (ratio > 0 ? ratio.clamp(0.02, 1.0) : 0.0) : 0.0,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: LinearGradient(
                      colors: percent > 90
                          ? [AppColor.errorContainer, AppColor.error]
                          : [
                              AppColor.primaryContainer,
                              AppColor.primary,
                              AppColor.secondary,
                            ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (percent > 90 ? AppColor.error : AppColor.primary)
                            .withValues(alpha: 0.5),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                RichText(
                  text: TextSpan(
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColor.onSurfaceVariant,
                    ),
                    children: [
                      TextSpan(
                        text: CurrencyFormatter.format(spent),
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          color: AppColor.onSurface,
                        ),
                      ),
                      const TextSpan(text: ' spent'),
                    ],
                  ),
                ),
                Text(
                  hasBudget
                      ? '${CurrencyFormatter.format(budget)} budget'
                      : 'Tap to set budget',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: hasBudget ? AppColor.onSurfaceVariant : AppColor.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentTransactionsHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            'Recent Transactions',
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColor.onSurface,
              letterSpacing: -0.2,
            ),
          ),
        ),
        InkWell(
          onTap: () {
            final navState = context.findAncestorStateOfType<MainNavigationScreenState>();
            navState?.navigateToTab(2);
          },
          child: Row(
            children: [
              Text(
                'See All',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColor.primary,
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColor.primary,
                size: 18,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionList(BuildContext context, TransactionProvider provider) {
    final list = provider.transactions;

    if (list.isNotEmpty) {
      final items = list.take(5).toList();
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final tx = items[index];
          final isIncome = tx.type == TransactionType.income;
          return InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AddTransactionScreen(existingTransaction: tx),
                ),
              );
            },
            borderRadius: BorderRadius.circular(16),
            child: _buildTransactionCard(
              title: tx.title,
              category: tx.categoryLabel.toUpperCase(),
              payment: tx.paymentType.name.toUpperCase(),
              time: DateFormat('MMM d, h:mm a').format(tx.date),
              amount: '${isIncome ? '+' : '-'}${CurrencyFormatter.format(tx.amount)}',
              isIncome: isIncome,
              icon: tx.category.icon,
              iconColor: isIncome ? AppColor.primary : AppColor.tertiary,
              notes: tx.notes,
            ),
          );
        },
      );
    }

    if (provider.isSyncing) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        decoration: BoxDecoration(
          color: AppColor.surfaceContainer,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppColor.outlineVariant.withValues(alpha: 0.25),
          ),
        ),
        child: Column(
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColor.primary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Syncing your transactions...',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColor.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    // Fresh Empty State
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColor.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColor.outlineVariant.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColor.surfaceContainerHighest,
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              color: AppColor.primary,
              size: 26,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No transactions yet',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColor.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Your ledger is fresh and ready. Tap + below to add your first transaction or scan a bill.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColor.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionCard({
    required String title,
    required String category,
    required String payment,
    required String time,
    required String amount,
    required bool isIncome,
    required IconData icon,
    required Color iconColor,
    String? notes,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColor.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColor.outlineVariant.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColor.surfaceContainerHighest,
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColor.onSurface,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '$category • $payment',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColor.onSurfaceVariant,
                  ),
                ),
                if (notes != null && notes.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    notes,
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                amount,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isIncome ? AppColor.primary : AppColor.tertiary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                time,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppColor.outline,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FlatSparklinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColor.outlineVariant.withValues(alpha: 0.35)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final y = size.height * 0.75;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RealtimeSparklinePainter extends CustomPainter {
  final List<double> points;
  final bool isPositive;

  const _RealtimeSparklinePainter({
    required this.points,
    this.isPositive = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final color = isPositive ? AppColor.primary : AppColor.secondary;

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.35),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (points.length == 1) {
      final path = Path();
      final y = size.height * 0.5;
      path.moveTo(0, size.height * 0.7);
      path.lineTo(size.width * 0.5, y);
      path.lineTo(size.width, y);

      final fillPath = Path.from(path)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();

      canvas.drawPath(fillPath, fillPaint);
      canvas.drawPath(path, strokePaint);
      return;
    }

    double minVal = points.first;
    double maxVal = points.first;
    for (var p in points) {
      if (p < minVal) minVal = p;
      if (p > maxVal) maxVal = p;
    }

    double range = maxVal - minVal;
    if (range <= 0) range = 1.0;

    final List<Offset> offsets = [];
    final dx = size.width / (points.length - 1);

    for (int i = 0; i < points.length; i++) {
      final normalized = (points[i] - minVal) / range;
      final y = size.height * 0.85 - (normalized * (size.height * 0.7));
      offsets.add(Offset(i * dx, y));
    }

    final path = Path();
    path.moveTo(offsets.first.dx, offsets.first.dy);

    for (int i = 0; i < offsets.length - 1; i++) {
      final p0 = offsets[i];
      final p1 = offsets[i + 1];
      final cpX = (p0.dx + p1.dx) / 2;
      path.cubicTo(cpX, p0.dy, cpX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _RealtimeSparklinePainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.isPositive != isPositive;
  }
}
