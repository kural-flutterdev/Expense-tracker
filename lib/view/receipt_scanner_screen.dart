import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../services/ocr_service.dart';
import '../utilities/app_colors.dart';
import '../utilities/app_theme.dart';
import '../utilities/transaction_provider.dart';
import 'add_transaction_screen.dart';

class ReceiptScannerScreen extends StatefulWidget {
  final bool returnResult;

  const ReceiptScannerScreen({super.key, this.returnResult = false});

  @override
  State<ReceiptScannerScreen> createState() => _ReceiptScannerScreenState();
}

class _ReceiptScannerScreenState extends State<ReceiptScannerScreen>
    with SingleTickerProviderStateMixin {
  final _ocrService = OcrService();
  bool _isFlashOn = true;
  bool _isProcessing = false;

  late AnimationController _laserController;
  late Animation<double> _laserAnimation;

  // Extracted data state
  String _detectedMerchant = '';
  String _detectedCategory = 'Others';
  String _detectedDate = '';
  DateTime? _detectedDateTime;
  double _detectedAmount = 0.0;
  String _confidence = '';
  String? _scannedImagePath;

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _laserAnimation = Tween<double>(begin: 0.1, end: 0.85).animate(
      CurvedAnimation(parent: _laserController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _laserController.dispose();
    _ocrService.dispose();
    super.dispose();
  }

  Future<void> _captureOrPickImage(ImageSource source) async {
    final autoCategorize = context.read<TransactionProvider>().isAiAutoCategorizeEnabled;
    setState(() => _isProcessing = true);

    final res = source == ImageSource.camera
        ? await _ocrService.scanBill(autoCategorize: autoCategorize)
        : await _ocrService.pickFromGallery(autoCategorize: autoCategorize);

    if (mounted) {
      setState(() {
        _isProcessing = false;
        if (res != null) {
          _scannedImagePath = res.imagePath;
          _detectedMerchant =
              (res.title != null && res.title!.isNotEmpty) ? res.title! : '';
          _detectedAmount =
              (res.amount != null && res.amount! > 0) ? res.amount! : 0.0;
          _detectedCategory = res.category;
          _detectedDateTime = res.date ?? DateTime.now();
          _detectedDate = DateFormat('d MMM, yyyy').format(_detectedDateTime!);
          _confidence = (_detectedAmount > 0 || _detectedMerchant.isNotEmpty)
              ? 'OCR Extracted'
              : 'No Text Found';
        }
      });

      if (res == null && _ocrService.lastError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_ocrService.lastError!)),
        );
      } else if (res != null && _detectedAmount <= 0 && _detectedMerchant.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No amount or merchant detected. Try a clearer receipt image.'),
          ),
        );
      }
    }
  }

  void _confirmAndAutoFill() {
    if (_detectedAmount <= 0 && _detectedMerchant.isEmpty) return;

    if (widget.returnResult && Navigator.canPop(context)) {
      Navigator.pop(context, {
        'title': _detectedMerchant.isNotEmpty ? _detectedMerchant : 'Scanned Expense',
        'amount': _detectedAmount,
        'category': _detectedCategory,
        'confidence': _confidence,
        'date': _detectedDateTime,
      });
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => AddTransactionScreen(
            initialTitle: _detectedMerchant.isNotEmpty ? _detectedMerchant : 'Scanned Expense',
            initialAmount: _detectedAmount > 0 ? _detectedAmount.toStringAsFixed(2) : '',
            initialCategory: _detectedCategory,
            initialDate: _detectedDateTime,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.canvasColor(context),
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                // Top Viewport Floating Camera HUD Controls
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColor.surfaceContainerHigh.withValues(alpha: 0.8),
                        ),
                        icon: const Icon(Icons.close_rounded, color: AppColor.onSurface, size: 20),
                      ),

                      // AI Document Detection Badge
                      Flexible(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColor.surfaceContainerLowest.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColor.outlineVariant.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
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
                              Flexible(
                                child: Text(
                                  'Receipt Auto-Detect: Active',
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColor.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Flash Toggle Action
                      IconButton(
                        onPressed: () => setState(() => _isFlashOn = !_isFlashOn),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColor.surfaceContainerHigh.withValues(alpha: 0.8),
                        ),
                        icon: Icon(
                          _isFlashOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                          color: _isFlashOn ? AppColor.primary : AppColor.onSurfaceVariant,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),

                // Camera Viewport Section
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Center(
                      child: Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxHeight: 460),
                        decoration: BoxDecoration(
                          color: AppColor.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AppColor.outlineVariant.withValues(alpha: 0.4),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.8),
                              blurRadius: 30,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // Viewport Content: Real Image if scanned, otherwise fresh viewfinder frame
                              Container(
                                width: double.infinity,
                                height: double.infinity,
                                color: const Color(0xFF141414),
                                child: _scannedImagePath != null
                                    ? (kIsWeb
                                        ? Image.network(
                                            _scannedImagePath!,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                _buildScannerPlaceholder(),
                                          )
                                        : Image.file(
                                            File(_scannedImagePath!),
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                _buildScannerPlaceholder(),
                                          ))
                                    : _buildScannerPlaceholder(),
                              ),

                              // Real-time HUD Grid Coordinate Crosshairs
                              CustomPaint(
                                size: Size.infinite,
                                painter: _CrosshairsPainter(),
                              ),

                              // Laser Scanner Beam Animation
                              AnimatedBuilder(
                                animation: _laserAnimation,
                                builder: (context, child) {
                                  return Positioned(
                                    top: 460 * _laserAnimation.value,
                                    left: 20,
                                    right: 20,
                                    child: Container(
                                      height: 2,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            Colors.transparent,
                                            AppColor.secondary,
                                            Colors.transparent,
                                          ],
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppColor.secondary.withValues(alpha: 0.8),
                                            blurRadius: 10,
                                            spreadRadius: 2,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),

                              // Dynamic OCR Bounding Box 1: Store Identifier
                              if (_detectedMerchant.isNotEmpty)
                                Positioned(
                                  top: 90,
                                  left: 40,
                                  right: 40,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: AppColor.primaryContainer.withValues(alpha: 0.25),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: AppColor.primary.withValues(alpha: 0.6),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _detectedMerchant.toUpperCase(),
                                          style: GoogleFonts.inter(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColor.onSurface,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: AppColor.primary,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            'DETECTED',
                                            style: GoogleFonts.inter(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              color: AppColor.onPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                              // Dynamic OCR Bounding Box 2: Total Sum
                              if (_detectedAmount > 0)
                                Positioned(
                                  bottom: 100,
                                  left: 40,
                                  right: 40,
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColor.surfaceContainerLowest.withValues(alpha: 0.9),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: AppColor.primary),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppColor.primary.withValues(alpha: 0.3),
                                          blurRadius: 14,
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'AMOUNT DETECTED',
                                              style: GoogleFonts.inter(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w700,
                                                color: AppColor.primary,
                                                letterSpacing: 1.0,
                                              ),
                                            ),
                                            Text(
                                              '${context.watch<TransactionProvider>().currencySymbol}${_detectedAmount.toStringAsFixed(2)}',
                                              style: GoogleFonts.outfit(
                                                fontSize: 22,
                                                fontWeight: FontWeight.w700,
                                                color: AppColor.onSurface,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          color: AppColor.primary,
                                          size: 24,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                              // FPS Shutter Pin
                              Positioned(
                                top: 14,
                                right: 14,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'ML KIT OCR',
                                    style: GoogleFonts.inter(
                                      fontSize: 10,
                                      color: AppColor.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Auto-Extracted Summary Card
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColor.surfaceContainerHigh.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColor.outlineVariant.withValues(alpha: 0.35),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      const Icon(Icons.auto_awesome_rounded,
                                          color: AppColor.primary, size: 16),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          _detectedMerchant.isNotEmpty
                                              ? 'Receipt Analyzed'
                                              : 'Ready to Scan',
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
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColor.primary.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      _confidence.isNotEmpty ? _confidence : 'AI Vision Standby',
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: AppColor.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppColor.surfaceContainerLowest,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    _detectedMerchant.isNotEmpty ? Icons.receipt_long_rounded : Icons.document_scanner_outlined,
                                    color: AppColor.primary,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _detectedMerchant.isNotEmpty ? _detectedMerchant : 'No Receipt Captured',
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: AppColor.onSurface,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _detectedMerchant.isNotEmpty
                                            ? '$_detectedCategory • $_detectedDate'
                                            : 'Tap Capture or Gallery below to scan bill',
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          color: AppColor.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_detectedAmount > 0)
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'TOTAL',
                                        style: GoogleFonts.inter(
                                          fontSize: 9,
                                          color: AppColor.onSurfaceVariant,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                      Text(
                                        '${context.watch<TransactionProvider>().currencySymbol}${_detectedAmount.toStringAsFixed(2)}',
                                        style: GoogleFonts.outfit(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: AppColor.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Action Bar Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _captureOrPickImage(ImageSource.camera),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                  color: AppColor.outlineVariant.withValues(alpha: 0.5),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              icon: const Icon(Icons.camera_alt_rounded,
                                  color: AppColor.onSurface, size: 18),
                              label: Text(
                                'Capture',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColor.onSurface,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _captureOrPickImage(ImageSource.gallery),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                  color: AppColor.outlineVariant.withValues(alpha: 0.5),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              icon: const Icon(Icons.photo_library_rounded,
                                  color: AppColor.onSurface, size: 18),
                              label: Text(
                                'Gallery',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColor.onSurface,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: (_detectedAmount > 0 || _detectedMerchant.isNotEmpty)
                                  ? _confirmAndAutoFill
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColor.primary,
                                foregroundColor: AppColor.onPrimary,
                                disabledBackgroundColor: AppColor.surfaceContainerHighest,
                                disabledForegroundColor: AppColor.outline,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                              label: Text(
                                'Auto-Fill',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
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

          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(color: AppColor.primary),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildScannerPlaceholder() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColor.surfaceContainerHighest.withValues(alpha: 0.4),
            ),
            child: const Icon(
              Icons.document_scanner_rounded,
              size: 32,
              color: AppColor.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Position Receipt Within Frame',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColor.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap Capture or Gallery below to scan',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColor.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _CrosshairsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColor.primary.withValues(alpha: 0.2)
      ..strokeWidth = 1;

    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), paint);
    canvas.drawLine(Offset(size.width / 2, 0), Offset(size.width / 2, size.height), paint);

    // Brackets
    final bracketPaint = Paint()
      ..color = AppColor.primary
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    const len = 20.0;
    const pad = 24.0;

    // Top Left
    canvas.drawLine(const Offset(pad, pad), const Offset(pad + len, pad), bracketPaint);
    canvas.drawLine(const Offset(pad, pad), const Offset(pad, pad + len), bracketPaint);

    // Top Right
    canvas.drawLine(Offset(size.width - pad, pad), Offset(size.width - pad - len, pad), bracketPaint);
    canvas.drawLine(Offset(size.width - pad, pad), Offset(size.width - pad, pad + len), bracketPaint);

    // Bottom Left
    canvas.drawLine(Offset(pad, size.height - pad), Offset(pad + len, size.height - pad), bracketPaint);
    canvas.drawLine(Offset(pad, size.height - pad), Offset(pad, size.height - pad - len), bracketPaint);

    // Bottom Right
    canvas.drawLine(Offset(size.width - pad, size.height - pad), Offset(size.width - pad - len, size.height - pad), bracketPaint);
    canvas.drawLine(Offset(size.width - pad, size.height - pad), Offset(size.width - pad, size.height - pad - len), bracketPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
