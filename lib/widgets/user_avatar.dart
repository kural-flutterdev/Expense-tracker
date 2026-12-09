import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../utilities/app_colors.dart';

class UserAvatar extends StatelessWidget {
  final double size;
  final bool showBorder;

  const UserAvatar({
    super.key,
    this.size = 36,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final photoUrl = user?.photoURL;
    final authService = AuthService();
    final name = user?.displayName ?? authService.savedUserName ?? 'Guest';
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'G';

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColor.surfaceContainerHigh,
        border: showBorder
            ? Border.all(
                color: AppColor.outlineVariant.withValues(alpha: 0.5),
                width: 1.5,
              )
            : null,
      ),
      child: ClipOval(
        child: (photoUrl != null && photoUrl.isNotEmpty)
            ? Image.network(
                photoUrl,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _buildFallback(initial),
              )
            : _buildFallback(initial),
      ),
    );
  }

  Widget _buildFallback(String initial) {
    return Container(
      color: AppColor.surfaceContainerHigh,
      child: Center(
        child: Text(
          initial,
          style: GoogleFonts.outfit(
            fontSize: size * 0.45,
            fontWeight: FontWeight.w700,
            color: AppColor.primary,
          ),
        ),
      ),
    );
  }
}
