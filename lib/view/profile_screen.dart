import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/hive_service.dart';
import '../utilities/app_colors.dart';
import '../utilities/app_theme.dart';
import '../utilities/currency_formatter.dart';
import '../utilities/export_helper.dart';
import '../utilities/theme_provider.dart';
import '../utilities/transaction_provider.dart';
import '../widgets/safe_delete_dialog.dart';
import '../widgets/user_avatar.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const int _developerUnlockTaps = 7;
  static const Duration _tapResetWindow = Duration(seconds: 3);

  final _authService = AuthService();
  final _hiveService = HiveService();
  bool _isOledTheme = true;
  int _footerTapCount = 0;
  DateTime? _lastFooterTapAt;

  @override
  void initState() {
    super.initState();
    _loadThemePreference();
  }

  Future<void> _loadThemePreference() async {
    try {
      final saved = await _hiveService.getOledTheme();
      if (saved != null && mounted) {
        setState(() => _isOledTheme = saved);
      }
    } catch (_) {}
  }

  Future<void> _toggleOledTheme(bool val) async {
    setState(() => _isOledTheme = val);
    try {
      await context.read<ThemeProvider>().setOledTheme(val);
    } catch (_) {
      try {
        await _hiveService.saveOledTheme(val);
      } catch (_) {}
    }
  }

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
    final user = _authService.currentUser;
    final isGuest = _authService.isGuestSession ||
        (user?.isAnonymous ?? false) ||
        (user == null && _authService.savedUserName == null);
    final firebaseName = user?.displayName?.trim();
    final firebaseEmail = user?.email?.trim();
    final displayName =
        (firebaseName != null && firebaseName.isNotEmpty ? firebaseName : null) ??
            _authService.savedUserName ??
            (isGuest ? 'Guest User' : 'User');
    final email =
        (firebaseEmail != null && firebaseEmail.isNotEmpty ? firebaseEmail : null) ??
            _authService.savedUserEmail ??
            (isGuest ? 'Local Storage Only' : 'No email linked');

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

                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          children: [
                            const SizedBox(height: 12),
                            // User Profile Header
                            _buildProfileHeader(isGuest, displayName, email),
                            const SizedBox(height: 24),

                            // Core Actions & System Settings Group
                            _buildPreferencesGroup(context, provider),
                            const SizedBox(height: 24),

                            const Spacer(),
                            _buildFooter(context, provider),
                            SizedBox(
                              height: MediaQuery.paddingOf(context).bottom + 12,
                            ),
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
                  child: Icon(Icons.person_rounded, color: AppColor.primary, size: 20),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Financial Profile',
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
              icon: const Icon(Icons.logout_rounded, color: AppColor.onSurfaceVariant),
              tooltip: 'Sign Out',
              onPressed: _signOut,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProfileHeader(bool isGuest, String displayName, String email) {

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
          subtitle: _isOledTheme ? 'OLED Pitch Black (Active)' : 'Obsidian Dark (Active)',
          trailing: Switch(
            value: _isOledTheme,
            activeThumbColor: AppColor.primary,
            onChanged: _toggleOledTheme,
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

        // Tile 4: On-Device Receipt Auto-Categorize
        _buildSettingTile(
          icon: Icons.document_scanner_rounded,
          iconColor: AppColor.primary,
          title: 'Receipt Auto-Categorize',
          subtitle: provider.isAiAutoCategorizeEnabled
              ? 'On-device ML Kit classification active'
              : 'Manual category selection on scanned bills',
          trailing: Switch(
            value: provider.isAiAutoCategorizeEnabled,
            activeThumbColor: AppColor.primary,
            onChanged: (val) => provider.setAiAutoCategorizeEnabled(val),
          ),
        ),
      ],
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
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Currency & Region',
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColor.onSurface,
                              ),
                            ),
                            Text(
                              'Select your preferred display currency',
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
                          onTap: () {
                            Navigator.pop(sheetContext);
                            provider.setCurrency(item.code);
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
                  Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColor.onSurface,
                    ),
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

  void _handleFooterTap(BuildContext context, TransactionProvider provider) {
    final now = DateTime.now();
    if (_lastFooterTapAt != null &&
        now.difference(_lastFooterTapAt!) > _tapResetWindow) {
      _footerTapCount = 0;
    }

    _lastFooterTapAt = now;
    _footerTapCount++;

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (_footerTapCount >= _developerUnlockTaps) {
      _footerTapCount = 0;
      _lastFooterTapAt = null;
      messenger?.hideCurrentSnackBar();
      _showDeveloperDiagnosticsSheet(context, provider);
      return;
    }

    if (_footerTapCount >= 4 && messenger != null) {
      final remaining = _developerUnlockTaps - _footerTapCount;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '$remaining more ${remaining == 1 ? 'tap' : 'taps'} to open Developer Diagnostics',
          ),
          duration: const Duration(milliseconds: 900),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showDeveloperDiagnosticsSheet(
    BuildContext parentContext,
    TransactionProvider provider,
  ) {
    showModalBottomSheet(
      context: parentContext,
      isScrollControlled: true,
      backgroundColor: AppColor.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final maxHeight = MediaQuery.of(sheetContext).size.height * 0.82;
        return Consumer<TransactionProvider>(
          builder: (context, txProvider, _) {
            final firebaseUser = _authService.currentUser;
            final uid = txProvider.activeUid ?? firebaseUser?.uid;
            final isGuest = _authService.isGuestSession ||
                (firebaseUser?.isAnonymous ?? false) ||
                uid == null;

            final String syncStatusLabel;
            final Color syncStatusColor;
            if (txProvider.isSyncing) {
              syncStatusLabel = 'Syncing with Cloud';
              syncStatusColor = AppColor.secondary;
            } else if (txProvider.activeUid != null && txProvider.hasFirestoreData) {
              syncStatusLabel = 'Cloud Synced';
              syncStatusColor = AppColor.primary;
            } else if (txProvider.activeUid != null) {
              syncStatusLabel = 'Cloud Pending / Cache';
              syncStatusColor = AppColor.tertiary;
            } else {
              syncStatusLabel = 'Local Only (Guest Mode)';
              syncStatusColor = AppColor.onSurfaceVariant;
            }

            return SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: SingleChildScrollView(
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
                              Icons.developer_mode_rounded,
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
                                  'Developer Diagnostics',
                                  style: GoogleFonts.outfit(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppColor.onSurface,
                                  ),
                                ),
                                Text(
                                  'Sync status, UID, local cache & maintenance tools',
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
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColor.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColor.outlineVariant.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          children: [
                            _buildDiagnosticRow(
                              label: 'Sync Status',
                              value: syncStatusLabel,
                              valueColor: syncStatusColor,
                            ),
                            const Divider(height: 16, color: AppColor.outlineVariant),
                            _buildDiagnosticRow(
                              label: 'Active UID',
                              value: uid ?? 'None (Guest)',
                              trailing: uid != null
                                  ? IconButton(
                                      tooltip: 'Copy UID',
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      icon: const Icon(
                                        Icons.copy_rounded,
                                        size: 16,
                                        color: AppColor.primary,
                                      ),
                                      onPressed: () async {
                                        await Clipboard.setData(ClipboardData(text: uid));
                                        if (parentContext.mounted) {
                                          ScaffoldMessenger.maybeOf(parentContext)?.showSnackBar(
                                            const SnackBar(
                                              content: Text('UID copied to clipboard'),
                                              behavior: SnackBarBehavior.floating,
                                            ),
                                          );
                                        }
                                      },
                                    )
                                  : null,
                            ),
                            const Divider(height: 16, color: AppColor.outlineVariant),
                            _buildDiagnosticRow(
                              label: 'Auth Mode',
                              value: isGuest
                                  ? 'Guest (Local Storage)'
                                  : 'Cloud (${_authService.savedProvider ?? 'firebase'})',
                            ),
                            const Divider(height: 16, color: AppColor.outlineVariant),
                            _buildDiagnosticRow(
                              label: 'Local Cache',
                              value:
                                  '${txProvider.localCachedTransactionCount} cached • ${txProvider.transactions.length} active',
                            ),
                            const Divider(height: 16, color: AppColor.outlineVariant),
                            _buildDiagnosticRow(
                              label: 'Config',
                              value:
                                  '${txProvider.currencyCode} • ${txProvider.hasMonthlyBudget ? CurrencyFormatter.format(txProvider.monthlyBudget) : 'Budget unset'}',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'TOOLS & MAINTENANCE',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColor.onSurfaceVariant,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildSettingTile(
                        icon: Icons.sync_rounded,
                        iconColor: AppColor.primary,
                        title: 'Force Sync / Reload',
                        subtitle: uid != null
                            ? 'Pull latest records from Firestore'
                            : 'Reload transactions from local Hive cache',
                        onTap: () async {
                          await txProvider.forceRefresh();
                          if (parentContext.mounted) {
                            ScaffoldMessenger.maybeOf(parentContext)?.showSnackBar(
                              const SnackBar(
                                content: Text('Diagnostics data refreshed'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColor.outline,
                          size: 20,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildSettingTile(
                        icon: Icons.cleaning_services_rounded,
                        iconColor: AppColor.secondary,
                        title: 'Clear Local Cache',
                        subtitle: 'Reset local Hive transactions & cached UID',
                        onTap: () => _confirmClearLocalCache(
                          parentContext,
                          sheetContext,
                          txProvider,
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColor.outline,
                          size: 20,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildSettingTile(
                        icon: Icons.delete_forever_rounded,
                        iconColor: AppColor.error,
                        title: 'Wipe All Transactions',
                        subtitle: 'Erase all records with 5s safety lock',
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _openWipeAllDialog(parentContext, txProvider);
                        },
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColor.error,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDiagnosticRow({
    required String label,
    required String value,
    Color? valueColor,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColor.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: valueColor ?? AppColor.onSurface,
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing,
        ],
      ],
    );
  }

  Future<void> _confirmClearLocalCache(
    BuildContext parentContext,
    BuildContext sheetContext,
    TransactionProvider provider,
  ) async {
    final isCloudUser = provider.activeUid != null;
    final confirmed = await showDialog<bool>(
      context: sheetContext,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColor.surfaceContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Clear Local Cache?',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.w700,
            color: AppColor.onSurface,
          ),
        ),
        content: Text(
          isCloudUser
              ? 'This clears the local Hive transaction cache and cached UID, then re-syncs from Firestore.'
              : 'You are in Guest mode. Clearing the local cache will remove locally stored transactions.',
          style: GoogleFonts.inter(
            fontSize: 13,
            color: AppColor.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColor.secondary,
              foregroundColor: AppColor.onPrimary,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Clear Cache'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await provider.clearLocalCache();
      if (parentContext.mounted) {
        ScaffoldMessenger.maybeOf(parentContext)?.showSnackBar(
          const SnackBar(
            content: Text('Local cache cleared'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _openWipeAllDialog(
    BuildContext parentContext,
    TransactionProvider provider,
  ) {
    showDialog(
      context: parentContext,
      barrierDismissible: false,
      builder: (_) => SafeDeleteDialog(
        onConfirm: () async {
          await provider.deleteAllTransactions();
          if (parentContext.mounted) {
            final messenger = ScaffoldMessenger.maybeOf(parentContext);
            messenger?.clearSnackBars();
            messenger?.showSnackBar(
              SnackBar(
                content: const Text('All transactions cleared.'),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 10),
                action: SnackBarAction(
                  label: 'UNDO',
                  textColor: AppColor.primary,
                  onPressed: () async {
                    await provider.undoDeleteAllTransactions();
                    if (parentContext.mounted) {
                      ScaffoldMessenger.maybeOf(parentContext)?.showSnackBar(
                        const SnackBar(
                          content: Text('Transactions restored.'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                ),
              ),
            );
          }
        },
      ),
    );
  }

  Widget _buildFooter(BuildContext context, TransactionProvider provider) {
    return TextButton(
      onPressed: () => _handleFooterTap(context, provider),
      style: const ButtonStyle(
        overlayColor: WidgetStatePropertyAll(Colors.transparent),
        splashFactory: NoSplash.splashFactory,
        backgroundColor: WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(Colors.transparent),
        surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
        foregroundColor: WidgetStatePropertyAll(AppColor.onSurfaceVariant),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 6, horizontal: 12),
        ),
        minimumSize: WidgetStatePropertyAll(Size.zero),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        animationDuration: Duration.zero,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.verified_user_rounded, color: AppColor.primary, size: 14),
          const SizedBox(width: 6),
          Text(
            'Expense Trace v1.0.0',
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
