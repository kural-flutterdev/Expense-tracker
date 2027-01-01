import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utilities/app_colors.dart';
import '../utilities/app_theme.dart';
import 'home_screen.dart';
import 'stats_screen.dart';
import 'expense_screen.dart';
import 'profile_screen.dart';
import 'add_transaction_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final int initialIndex;
  const MainNavigationScreen({super.key, this.initialIndex = 0});

  @override
  MainNavigationScreenState createState() => MainNavigationScreenState();
}

class MainNavigationScreenState extends State<MainNavigationScreen> {
  late int _selectedIndex;
  final GlobalKey<ExpenseScreenState> _expenseScreenKey =
      GlobalKey<ExpenseScreenState>();
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _pages = [
      const HomeScreen(),
      const StatsScreen(),
      ExpenseScreen(key: _expenseScreenKey),
      const ProfileScreen(),
    ];
  }

  void navigateToTab(int index) {
    if (index >= 0 && index < _pages.length) {
      setState(() => _selectedIndex = index);
    }
  }

  void navigateToActivity({DateTime? month}) {
    setState(() => _selectedIndex = 2);
    if (month != null) {
      _expenseScreenKey.currentState?.filterByMonth(month, showAllFlows: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.canvasColor(context),
      extendBody: true,
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),
      bottomNavigationBar: _buildStitchFloatingNavBar(),
    );
  }

  Widget _buildStitchFloatingNavBar() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 20, right: 20, bottom: 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColor.surfaceContainerLowest.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColor.outlineVariant.withValues(alpha: 0.35),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.6),
                    blurRadius: 32,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  // Tab 0: Home
                  Expanded(
                    child: _buildNavButton(
                      index: 0,
                      icon: Icons.grid_view_rounded,
                      label: 'Home',
                    ),
                  ),
                  // Tab 1: Stats
                  Expanded(
                    child: _buildNavButton(
                      index: 1,
                      icon: Icons.analytics_rounded,
                      label: 'Stats',
                    ),
                  ),

                  // Center Floating Action Button (Stitch Gradient Glow Pill)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Transform.translate(
                      offset: const Offset(0, -6),
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const AddTransactionScreen(),
                            ),
                          );
                        },
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [AppColor.primaryContainer, AppColor.secondary],
                              begin: Alignment.bottomLeft,
                              end: Alignment.topRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColor.primary.withValues(alpha: 0.45),
                                blurRadius: 18,
                                spreadRadius: 2,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.add_rounded,
                              color: AppColor.onPrimary,
                              size: 32,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Tab 2: Activity
                  Expanded(
                    child: _buildNavButton(
                      index: 2,
                      icon: Icons.receipt_long_rounded,
                      label: 'Activity',
                    ),
                  ),
                  // Tab 3: Profile
                  Expanded(
                    child: _buildNavButton(
                      index: 3,
                      icon: Icons.person_rounded,
                      label: 'Profile',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavButton({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _selectedIndex == index;

    return InkWell(
      onTap: () => setState(() => _selectedIndex = index),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected ? AppColor.primary : AppColor.onSurfaceVariant,
              size: 22,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? AppColor.primary : AppColor.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
