import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/categories_data.dart';
import '../models/payment_type.dart';
import '../models/transaction.dart';
import '../models/transaction_type.dart';
import '../utilities/app_colors.dart';
import '../utilities/app_theme.dart';
import '../utilities/transaction_provider.dart';
import 'receipt_scanner_screen.dart';

class AddTransactionScreen extends StatefulWidget {
  final String? initialAmount;
  final String? initialTitle;
  final String? initialCategory;
  final DateTime? initialDate;
  final Transaction? existingTransaction;

  const AddTransactionScreen({
    super.key,
    this.initialAmount,
    this.initialTitle,
    this.initialCategory,
    this.initialDate,
    this.existingTransaction,
  });

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _memoController;
  final FocusNode _amountFocusNode = FocusNode();
  DateTime _selectedDate = DateTime.now();
  TransactionType _selectedType = TransactionType.expense;
  late Category _selectedCategory;
  PaymentType _selectedPaymentType = PaymentType.upi;
  bool _isScanned = false;
  bool _isSaving = false;
  String _scanMatchStatus = 'OCR Extracted';

  bool get _isEditing => widget.existingTransaction != null;

  @override
  void initState() {
    super.initState();
    _amountFocusNode.addListener(() {
      if (mounted) setState(() {});
    });

    final existing = widget.existingTransaction;
    if (existing != null) {
      _titleController = TextEditingController(text: existing.title);
      _amountController = TextEditingController(
        text: existing.amount % 1 == 0
            ? existing.amount.toStringAsFixed(0)
            : existing.amount.toStringAsFixed(2),
      );
      _memoController = TextEditingController(text: existing.notes ?? '');
      _selectedDate = existing.date;
      _selectedType = existing.type;
      _selectedPaymentType = existing.paymentType;
      final match = categoryMap[existing.categoryLabel.toLowerCase()];
      _selectedCategory = match ?? getCategoriesByType(_selectedType).first;
    } else {
      _titleController = TextEditingController(text: widget.initialTitle ?? '');
      _amountController = TextEditingController(text: widget.initialAmount ?? '');
      _memoController = TextEditingController();
      _selectedDate = widget.initialDate ?? DateTime.now();

      final categories = getCategoriesByType(TransactionType.expense);
      _selectedCategory = categories.first;

      if (widget.initialCategory != null) {
        final match = categoryMap[widget.initialCategory!.toLowerCase()];
        if (match != null) {
          _selectedType = match.type;
          _selectedCategory = match;
        }
      }

      if (widget.initialAmount != null || widget.initialTitle != null) {
        _isScanned = true;
      }
    }
  }

  @override
  void dispose() {
    _amountFocusNode.dispose();
    _titleController.dispose();
    _amountController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  void _onTypeChanged(TransactionType type) {
    setState(() {
      _selectedType = type;
      _selectedCategory = getCategoriesByType(type).first;
    });
  }

  Future<void> _pickDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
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

    if (pickedDate != null && mounted) {
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_selectedDate),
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

      if (pickedTime != null && mounted) {
        setState(() {
          _selectedDate = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  Future<void> _launchScanner() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => const ReceiptScannerScreen(returnResult: true),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        if (result['amount'] != null && (result['amount'] as double) > 0) {
          _amountController.text = (result['amount'] as double).toStringAsFixed(2);
        }
        if (result['title'] != null) {
          _titleController.text = result['title'];
        }
        if (result['category'] != null) {
          final cat = categoryMap[result['category'].toString().toLowerCase()];
          if (cat != null) {
            _selectedType = cat.type;
            _selectedCategory = cat;
          }
        }
        if (result['date'] is DateTime) {
          _selectedDate = result['date'] as DateTime;
        }
        _isScanned = true;
        if (result['confidence'] != null) {
          final conf = result['confidence'];
          if (conf is double) {
            _scanMatchStatus =
                conf > 0 ? '${(conf * 100).toStringAsFixed(1)}% Match' : 'OCR Extracted';
          } else if (conf is String && conf.isNotEmpty) {
            _scanMatchStatus = conf;
          }
        } else {
          _scanMatchStatus = 'OCR Extracted';
        }
      });
    }
  }

  Future<void> _saveTransaction() async {
    if (_isSaving) return;

    final amount = double.tryParse(_amountController.text.trim());
    final rawTitle = _titleController.text.trim();
    final isIncome = _selectedType == TransactionType.income;

    if (amount == null || amount <= 0 || (!isIncome && rawTitle.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isIncome
                ? 'Please enter a valid amount'
                : 'Please enter a valid merchant name and amount',
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    setState(() => _isSaving = true);
    try {
      final title = rawTitle.isNotEmpty ? rawTitle : _selectedCategory.label;
      final notes = _memoController.text.trim();

      final transaction = Transaction(
        id: widget.existingTransaction?.id ?? const Uuid().v4(),
        title: title,
        amount: amount,
        paymentType: _selectedPaymentType,
        categoryLabel: _selectedCategory.label,
        type: _selectedType,
        date: _selectedDate,
        notes: notes.isNotEmpty ? notes : null,
      );

      await context.read<TransactionProvider>().addTransaction(transaction);
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteExistingTransaction() async {
    final existing = widget.existingTransaction;
    if (existing == null || _isSaving) return;
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    setState(() => _isSaving = true);
    try {
      await context.read<TransactionProvider>().deleteTransaction(existing.id);
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = getCategoriesByType(_selectedType);
    final formattedTime = DateFormat('EEE, d MMM y • hh:mm a').format(_selectedDate);
    final currentAmount = double.tryParse(_amountController.text) ?? 0.0;

    return Scaffold(
      backgroundColor: AppTheme.canvasColor(context),
      body: Stack(
        children: [
          // Ambient Glow
          Positioned(
            top: -40,
            left: MediaQuery.of(context).size.width / 2 - 160,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColor.primary.withValues(alpha: 0.10),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                                  color: AppColor.onSurface, size: 20),
                              onPressed: () => Navigator.pop(context),
                            ),
                            Flexible(
                              child: Text(
                                _isEditing ? 'Edit Transaction' : 'Add Transaction',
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
                          if (_isEditing)
                            IconButton(
                              tooltip: 'Delete Transaction',
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: AppColor.error, size: 22),
                              onPressed: _isSaving ? null : _deleteExistingTransaction,
                            ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                color: AppColor.onSurfaceVariant, size: 22),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // New Entry Header
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColor.primary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _isEditing ? 'Update Details' : 'New Entry',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: AppColor.onSurface,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Segmented Flow Toggle (Expense / Income)
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColor.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColor.outlineVariant.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => _onTypeChanged(TransactionType.expense),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    decoration: BoxDecoration(
                                      color: _selectedType == TransactionType.expense
                                          ? AppColor.surfaceContainerHigh
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(999),
                                      boxShadow: _selectedType == TransactionType.expense
                                          ? [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.3),
                                                blurRadius: 4,
                                              )
                                            ]
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.arrow_downward_rounded,
                                          color: _selectedType == TransactionType.expense
                                              ? AppColor.tertiary
                                              : AppColor.onSurfaceVariant,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Expense',
                                          style: GoogleFonts.inter(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: _selectedType == TransactionType.expense
                                                ? AppColor.tertiary
                                                : AppColor.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: InkWell(
                                  onTap: () => _onTypeChanged(TransactionType.income),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    decoration: BoxDecoration(
                                      color: _selectedType == TransactionType.income
                                          ? AppColor.surfaceContainerHigh
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(999),
                                      boxShadow: _selectedType == TransactionType.income
                                          ? [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.3),
                                                blurRadius: 4,
                                              )
                                            ]
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.arrow_upward_rounded,
                                          color: _selectedType == TransactionType.income
                                              ? AppColor.primary
                                              : AppColor.onSurfaceVariant,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Income',
                                          style: GoogleFonts.inter(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: _selectedType == TransactionType.income
                                                ? AppColor.primary
                                                : AppColor.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 18),

                        // Hero Amount Entry + OCR Smart Camera Trigger
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: AppColor.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _amountFocusNode.hasFocus
                                  ? AppColor.primary.withValues(alpha: 0.6)
                                  : AppColor.outlineVariant.withValues(alpha: 0.35),
                              width: _amountFocusNode.hasFocus ? 1.5 : 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _amountFocusNode.hasFocus
                                    ? AppColor.primary.withValues(alpha: 0.12)
                                    : Colors.black.withValues(alpha: 0.4),
                                blurRadius: _amountFocusNode.hasFocus ? 24 : 20,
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
                                    _selectedType == TransactionType.expense
                                        ? 'AMOUNT SPENT'
                                        : 'AMOUNT RECEIVED',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColor.onSurfaceVariant,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColor.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.auto_awesome_rounded,
                                            color: AppColor.primary, size: 12),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Instant Log',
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
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    context.watch<TransactionProvider>().currencySymbol.trim(),
                                    style: GoogleFonts.outfit(
                                      fontSize: 36,
                                      fontWeight: FontWeight.w700,
                                      color: (_amountFocusNode.hasFocus || _amountController.text.isNotEmpty)
                                          ? AppColor.primary
                                          : AppColor.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      focusNode: _amountFocusNode,
                                      controller: _amountController,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      cursorColor: AppColor.primary,
                                      cursorWidth: 2.5,
                                      cursorRadius: const Radius.circular(2),
                                      style: GoogleFonts.outfit(
                                        fontSize: 36,
                                        fontWeight: FontWeight.w700,
                                        color: AppColor.onSurface,
                                        letterSpacing: -0.5,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: '0.00',
                                        hintStyle: GoogleFonts.outfit(
                                          fontSize: 36,
                                          fontWeight: FontWeight.w700,
                                          color: AppColor.outline.withValues(alpha: 0.35),
                                          letterSpacing: -0.5,
                                        ),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        disabledBorder: InputBorder.none,
                                        errorBorder: InputBorder.none,
                                        focusedErrorBorder: InputBorder.none,
                                        filled: false,
                                        fillColor: Colors.transparent,
                                        contentPadding: EdgeInsets.zero,
                                        isDense: true,
                                      ),
                                      onChanged: (val) => setState(() {}),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // OCR Button Trigger
                                  InkWell(
                                    onTap: _launchScanner,
                                    borderRadius: BorderRadius.circular(16),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: AppColor.surfaceContainer,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: AppColor.outlineVariant.withValues(alpha: 0.3),
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          Stack(
                                            children: [
                                              Container(
                                                width: 44,
                                                height: 44,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: AppColor.primary.withValues(alpha: 0.15),
                                                ),
                                                child: const Icon(
                                                  Icons.document_scanner_rounded,
                                                  color: AppColor.primary,
                                                  size: 22,
                                                ),
                                              ),
                                              Positioned(
                                                top: 0,
                                                right: 0,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(
                                                      horizontal: 4, vertical: 1),
                                                  decoration: BoxDecoration(
                                                    color: AppColor.primary,
                                                    borderRadius: BorderRadius.circular(999),
                                                  ),
                                                  child: Text(
                                                    'OCR',
                                                    style: GoogleFonts.inter(
                                                      fontSize: 8,
                                                      fontWeight: FontWeight.w800,
                                                      color: AppColor.onPrimary,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Scan Bill',
                                            style: GoogleFonts.inter(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: AppColor.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              // OCR Status Toast
                              if (_isScanned) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppColor.surfaceContainerHighest.withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.verified_rounded,
                                              color: AppColor.primary, size: 14),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Scanned from document',
                                            style: GoogleFonts.inter(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                              color: AppColor.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        _scanMatchStatus,
                                        style: GoogleFonts.inter(
                                          fontSize: 10,
                                          color: AppColor.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        const SizedBox(height: 18),

                        // Merchant / Payee Field
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColor.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColor.outlineVariant.withValues(alpha: 0.3),
                            ),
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
                                child: Icon(
                                  _selectedType == TransactionType.income
                                      ? Icons.business_center_rounded
                                      : Icons.storefront_rounded,
                                  color: AppColor.onSurfaceVariant,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _selectedType == TransactionType.income
                                          ? 'Source / Payer (Optional)'
                                          : 'Merchant / Payee',
                                      style: GoogleFonts.inter(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: AppColor.onSurfaceVariant,
                                      ),
                                    ),
                                    TextField(
                                      controller: _titleController,
                                      style: GoogleFonts.inter(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: AppColor.onSurface,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: _selectedType == TransactionType.income
                                            ? 'e.g. Office Salary, Client, Dividend'
                                            : 'e.g. Grocery Store, Coffee, Rent',
                                        hintStyle: GoogleFonts.inter(
                                          fontSize: 14,
                                          color: AppColor.outline.withValues(alpha: 0.5),
                                        ),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        filled: false,
                                        fillColor: Colors.transparent,
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.cancel_rounded,
                                    color: AppColor.outline, size: 18),
                                onPressed: () => _titleController.clear(),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Date & Timestamp Selector
                        InkWell(
                          onTap: _pickDateTime,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColor.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColor.outlineVariant.withValues(alpha: 0.3),
                              ),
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
                                  child: const Icon(
                                    Icons.calendar_today_rounded,
                                    color: AppColor.onSurfaceVariant,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Transaction Time',
                                        style: GoogleFonts.inter(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w500,
                                          color: AppColor.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        formattedTime,
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: AppColor.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.expand_more_rounded,
                                  color: AppColor.onSurfaceVariant,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 22),

                        // Classification (Category Pill Rail)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'CLASSIFICATION',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColor.onSurface,
                                letterSpacing: 0.8,
                              ),
                            ),
                            Text(
                              '${categories.length} Categories',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColor.primary,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),

                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          child: Row(
                            children: categories.map((cat) {
                              final isSelected = _selectedCategory.label == cat.label;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: InkWell(
                                  onTap: () => setState(() => _selectedCategory = cat),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColor.primary
                                          : AppColor.surfaceContainerLow,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: isSelected
                                            ? AppColor.primary
                                            : AppColor.outlineVariant.withValues(alpha: 0.3),
                                      ),
                                      boxShadow: isSelected
                                          ? [
                                              BoxShadow(
                                                color: AppColor.primary.withValues(alpha: 0.4),
                                                blurRadius: 10,
                                              )
                                            ]
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          cat.icon,
                                          size: 16,
                                          color: isSelected
                                              ? AppColor.onPrimary
                                              : AppColor.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          cat.label,
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: isSelected
                                                ? AppColor.onPrimary
                                                : AppColor.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),

                        const SizedBox(height: 22),

                        // Payment Method (Debit Source / Credit To)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _selectedType == TransactionType.income
                                  ? 'CREDIT TO'
                                  : 'DEBIT SOURCE',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColor.onSurface,
                                letterSpacing: 0.8,
                              ),
                            ),
                            Text(
                              'Default: ${_selectedPaymentType.name.toUpperCase()}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: AppColor.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),

                        Column(
                          children: [
                            // 1. UPI Handle
                            _buildPaymentTile(
                              type: PaymentType.upi,
                              title: 'UPI Handle',
                              subtitle: 'Google Pay / PhonePe / UPI',
                              icon: Icons.account_balance_wallet_rounded,
                            ),
                            const SizedBox(height: 8),
                            // 2. Card
                            _buildPaymentTile(
                              type: PaymentType.card,
                              title: 'Debit / Credit Card',
                              subtitle: 'Visa / Mastercard / RuPay',
                              icon: Icons.credit_card_rounded,
                            ),
                            const SizedBox(height: 8),
                            // 3. Cash
                            _buildPaymentTile(
                              type: PaymentType.cash,
                              title: 'Liquid Cash',
                              subtitle: 'Wallet balance',
                              icon: Icons.payments_rounded,
                            ),
                          ],
                        ),

                        const SizedBox(height: 20),

                        // Notes & Smart Tags
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColor.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColor.outlineVariant.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColor.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.label_rounded,
                                  color: AppColor.onSurfaceVariant,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Notes & Smart Tags',
                                      style: GoogleFonts.inter(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: AppColor.onSurfaceVariant,
                                      ),
                                    ),
                                    TextField(
                                      controller: _memoController,
                                      maxLines: 2,
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        color: AppColor.onSurface,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Add notes or tags (optional)...',
                                        hintStyle: GoogleFonts.inter(
                                          fontSize: 13,
                                          color: AppColor.outline.withValues(alpha: 0.5),
                                        ),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        filled: false,
                                        fillColor: Colors.transparent,
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 100), // Spacing for bottom button
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Persistent Floating Bottom Button
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveTransaction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColor.primary,
                  foregroundColor: AppColor.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  shadowColor: AppColor.primary.withValues(alpha: 0.5),
                  elevation: 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle_rounded, size: 22),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '${_isEditing ? 'Update Transaction' : 'Save Transaction'} • ${context.watch<TransactionProvider>().currencySymbol}${currentAmount.toStringAsFixed(2)}',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentTile({
    required PaymentType type,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _selectedPaymentType == type;

    return InkWell(
      onTap: () => setState(() => _selectedPaymentType = type),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? AppColor.surfaceContainerHigh : AppColor.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColor.primary.withValues(alpha: 0.6)
                : AppColor.outlineVariant.withValues(alpha: 0.25),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColor.primary.withValues(alpha: 0.15),
                    blurRadius: 10,
                  )
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected
                    ? AppColor.primary.withValues(alpha: 0.2)
                    : AppColor.surfaceContainerHighest,
              ),
              child: Icon(
                icon,
                color: isSelected ? AppColor.primary : AppColor.onSurfaceVariant,
                size: 20,
              ),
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
                  ),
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
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? AppColor.primary : AppColor.surfaceContainerHighest,
              ),
              child: isSelected
                  ? const Icon(Icons.check_rounded, color: AppColor.onPrimary, size: 14)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
