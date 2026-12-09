import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../utilities/app_colors.dart';
import '../utilities/currency_formatter.dart';
import '../utilities/export_helper.dart';
import '../utilities/transaction_provider.dart';
import '../widgets/user_avatar.dart';
import 'login_screen.dart';
import 'receipt_scanner_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _authService = AuthService();
  bool _isOledTheme = true;

  void _signOut() async {
    await _authService.signOut();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final isGuest = user == null && _authService.savedUserName == null;
    final displayName = user?.displayName ?? _authService.savedUserName ?? (isGuest ? 'Guest User' : 'User');
    final email = user?.email ?? _authService.savedUserEmail ?? (isGuest ? 'Local Storage Only' : 'No email linked');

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
              height: 200,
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
                return CustomScrollView(
                  slivers: [
                    // Top App Header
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
                          children: [
                            const SizedBox(height: 12),
                            // User Profile Header
                            _buildProfileHeader(user, displayName, email),
                            const SizedBox(height: 24),

                            // Financial Health Metric Card (Hero Widget)
                            _buildHealthCard(provider),
                            const SizedBox(height: 24),

                            // Core Actions & System Settings Group
                            _buildPreferencesGroup(context, provider),
                            const SizedBox(height: 24),

                            _buildFooter(),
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
                child: Icon(Icons.person_rounded, color: AppColor.primary, size: 20),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Financial Profile',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColor.onSurface,
              ),
            ),
          ],
        ),
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.logout_rounded, color: AppColor.onSurfaceVariant),
              tooltip: 'Sign Out',
              onPressed: _signOut,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProfileHeader(User? user, String displayName, String email) {
    final isGuest = AuthService().isGuestSession;

    return Column(
      children: [
        // Avatar with glowing halo ring & online status indicator
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [AppColor.primary, AppColor.secondary, AppColor.primaryContainer],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColor.primary.withValues(alpha: 0.35),
                    blurRadius: 24,
                  ),
                ],
              ),
            ),
            const UserAvatar(size: 94, showBorder: false),
            Positioned(
              bottom: 2,
              right: 6,
              child: Container(
                width: 20,
                height: 20,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColor.surfaceContainerLowest,
                ),
                child: Center(
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColor.primary,
                      boxShadow: [
                        BoxShadow(
                          color: AppColor.primary.withValues(alpha: 0.8),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // User Name & Verified Icon
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              displayName,
              style: GoogleFonts.outfit(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColor.onSurface,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.verified_rounded,
              color: AppColor.primary,
              size: 20,
            ),
          ],
        ),

        const SizedBox(height: 6),

        // Account Badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: AppColor.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColor.secondaryFixed,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                isGuest ? 'GUEST PASS' : 'ACCOUNT ACTIVE',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColor.primary,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(width: 6),
              const Text('•', style: TextStyle(color: AppColor.outline, fontSize: 10)),
              const SizedBox(width: 6),
              Text(
                isGuest ? 'LOCAL MODE' : 'CLOUD SYNC',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColor.secondaryFixed,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 4),
        Text(
          email,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColor.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildHealthCard(TransactionProvider provider) {
    final hasTxns = provider.transactions.isNotEmpty;
    final savingsRatio = provider.savingsRatio;
    final savingsPct = (savingsRatio * 100).toInt();
    final healthScore = hasTxns
        ? (70 + (savingsRatio * 28)).toInt().clamp(60, 99)
        : 100;
    final isOptimal = healthScore >= 85;
    final grade = hasTxns
        ? (healthScore >= 90 ? 'GRADE A+' : (healthScore >= 80 ? 'GRADE A' : 'GRADE B'))
        : 'GRADE A+ (BASELINE)';
    final netWorthVal = CurrencyFormatter.format(provider.totalBalance);
    final emergencyVal = (hasTxns && provider.totalExpense > 0)
        ? '${(provider.totalBalance / provider.totalExpense).clamp(0.0, 99.0).toStringAsFixed(1)} Mo'
        : '--';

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
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColor.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.shield_rounded,
                      color: AppColor.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FINANCIAL VITALS',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColor.onSurfaceVariant,
                          letterSpacing: 0.8,
                        ),
                      ),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: 'Health Score: $healthScore',
                              style: GoogleFonts.outfit(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColor.onSurface,
                              ),
                            ),
                            TextSpan(
                              text: '/100',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppColor.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColor.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isOptimal ? 'Optimal' : 'Moderate',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColor.primary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Gauge Meter Visual + Savings Rate Breakdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: AppColor.surfaceContainer.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                // Custom Circular Progress Gauge Arc
                SizedBox(
                  width: 100,
                  height: 100,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(100, 100),
                        painter: _CircularGaugePainter(
                          progress: (healthScore / 100).clamp(0.05, 1.0),
                          trackColor: AppColor.surfaceContainerHighest.withValues(alpha: 0.5),
                          gradientColors: const [
                            AppColor.primary,
                            AppColor.primaryContainer,
                            AppColor.secondary,
                          ],
                          strokeWidth: 8.0,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$healthScore',
                            style: GoogleFonts.outfit(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: AppColor.onSurface,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            grade,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColor.primary,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 16),

                // Right Metric
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SAVINGS RATIO',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColor.onSurfaceVariant,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '$savingsPct%',
                            style: GoogleFonts.outfit(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: AppColor.primary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'of income',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColor.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColor.secondaryContainer.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.trending_up_rounded, color: AppColor.primary, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              '+5% vs baseline',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColor.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Key Stats Row Trio
          Row(
            children: [
              _buildTrioStat('Net Worth', netWorthVal, AppColor.onSurface),
              const SizedBox(width: 8),
              _buildTrioStat('Emergency', emergencyVal, AppColor.secondary),
              const SizedBox(width: 8),
              _buildTrioStat('Total Debt', '${provider.currencySymbol}0', AppColor.primary),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrioStat(String title, String val, Color valColor) {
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
            const SizedBox(height: 2),
            Text(
              val,
              style: GoogleFonts.outfit(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: valColor,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreferencesGroup(BuildContext context, TransactionProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'PREFERENCES & GOVERNANCE',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColor.onSurfaceVariant,
                letterSpacing: 0.8,
              ),
            ),
            Text(
              'Customize',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColor.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Tile 1: Export Statement
        _buildSettingTile(
          icon: Icons.download_rounded,
          iconColor: AppColor.primary,
          title: 'Export Statement',
          subtitle: 'Download certified PDF or CSV ledger',
          onTap: () => ExportHelper.showExportOptions(context, provider),
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColor.outline, size: 20),
        ),
        const SizedBox(height: 8),

        // Tile 2: Appearance & Theme
        _buildSettingTile(
          icon: Icons.dark_mode_rounded,
          iconColor: AppColor.secondary,
          title: 'Appearance & Theme',
          subtitle: _isOledTheme ? 'OLED Pitch Black (Active)' : 'Default Dark',
          trailing: Switch(
            value: _isOledTheme,
            activeThumbColor: AppColor.primary,
            onChanged: (val) => setState(() => _isOledTheme = val),
          ),
        ),
        const SizedBox(height: 8),

        // Tile 3: Currency & Region
        _buildSettingTile(
          icon: Icons.payments_rounded,
          iconColor: AppColor.secondaryFixed,
          title: 'Currency & Region',
          subtitle: provider.currency.displaySubtitle,
          onTap: () => _showCurrencyPickerSheet(context, provider),
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColor.outline, size: 20),
        ),
        const SizedBox(height: 8),

        // Tile 4: AI Receipt Intelligence
        _buildSettingTile(
          icon: Icons.auto_awesome_rounded,
          iconColor: AppColor.primary,
          title: 'AI Receipt Intelligence',
          subtitle: provider.isAiAutoCategorizeEnabled
              ? 'Auto-categorize with Vision Engine • Active'
              : 'Auto-categorize paused (manual selection)',
          badgeText: provider.isAiAutoCategorizeEnabled ? 'GPT-4V' : 'OFF',
          onTap: () => _showAiIntelligenceSheet(context, provider),
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColor.outline, size: 20),
        ),
      ],
    );
  }

  void _showAiIntelligenceSheet(BuildContext context, TransactionProvider provider) {
    const categories = [
      'Food',
      'Transportation',
      'Utilities',
      'Shopping',
      'Health',
      'Entertainment',
      'Education',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColor.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return Consumer<TransactionProvider>(
          builder: (context, txProvider, _) {
            final isEnabled = txProvider.isAiAutoCategorizeEnabled;
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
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
                            Icons.auto_awesome_rounded,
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
                                'AI Receipt Intelligence',
                                style: GoogleFonts.outfit(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColor.onSurface,
                                ),
                              ),
                              Text(
                                'On-device OCR & smart merchant classification',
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
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColor.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isEnabled
                              ? AppColor.primary.withValues(alpha: 0.5)
                              : AppColor.outlineVariant.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Auto-Categorize Receipts',
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColor.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isEnabled
                                      ? 'Automatically assigns category from merchant & bill text'
                                      : 'Scanned bills default to Others until you pick a category',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppColor.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: isEnabled,
                            activeThumbColor: AppColor.primary,
                            onChanged: (val) => txProvider.setAiAutoCategorizeEnabled(val),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'DETECTED CATEGORIES',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColor.onSurfaceVariant,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: categories
                          .map(
                            (cat) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppColor.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColor.outlineVariant.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                cat,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: AppColor.onSurface,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColor.primary,
                          foregroundColor: AppColor.onPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ReceiptScannerScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.document_scanner_rounded, size: 18),
                        label: Text(
                          'Scan Receipt Now',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showCurrencyPickerSheet(BuildContext context, TransactionProvider provider) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColor.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final maxHeight = MediaQuery.of(sheetContext).size.height * 0.72;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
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
                          color: AppColor.secondaryFixed.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.payments_rounded,
                          color: AppColor.secondaryFixed,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Currency & Region',
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColor.onSurface,
                            ),
                          ),
                          Text(
                            'Select your preferred display currency',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: AppColor.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: CurrencyFormatter.supportedCurrencies.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = CurrencyFormatter.supportedCurrencies[index];
                        final isSelected = item.code == provider.currencyCode;
                        return InkWell(
                          onTap: () async {
                            await provider.setCurrency(item.code);
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                            }
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColor.surfaceContainerHigh
                                  : AppColor.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? AppColor.primary.withValues(alpha: 0.6)
                                    : AppColor.outlineVariant.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColor.primary.withValues(alpha: 0.2)
                                        : AppColor.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Center(
                                    child: Text(
                                      item.symbol.trim(),
                                      style: GoogleFonts.outfit(
                                        fontSize: item.symbol.trim().length > 2 ? 11 : 16,
                                        fontWeight: FontWeight.w700,
                                        color: isSelected
                                            ? AppColor.primary
                                            : AppColor.onSurface,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${item.name} (${item.code})',
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColor.onSurface,
                                        ),
                                      ),
                                      Text(
                                        item.region,
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          color: AppColor.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColor.primary,
                                    size: 20,
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    String? badgeText,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColor.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColor.outlineVariant.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColor.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColor.onSurface,
                        ),
                      ),
                      if (badgeText != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColor.primaryContainer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            badgeText,
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: AppColor.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppColor.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.verified_user_rounded, color: AppColor.primary, size: 14),
          const SizedBox(width: 6),
          Text(
            'Expense Trace v2.4.1 (Build 8902)',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColor.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _CircularGaugePainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final List<Color> gradientColors;
  final double strokeWidth;

  const _CircularGaugePainter({
    required this.progress,
    required this.trackColor,
    required this.gradientColors,
    this.strokeWidth = 8.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // 1. Background Track with rounded caps
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    // 2. Glowing Gradient Arc
    if (progress > 0) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      final arcPaint = Paint()
        ..shader = SweepGradient(
          startAngle: 0.0,
          endAngle: 2 * math.pi,
          colors: gradientColors,
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      const startAngle = -math.pi / 2;
      final sweepAngle = 2 * math.pi * progress.clamp(0.01, 1.0);

      canvas.drawArc(rect, startAngle, sweepAngle, false, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CircularGaugePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
