import 'package:expense_trace/models/transaction.dart';
import 'package:expense_trace/models/transaction_type.dart';
import 'package:expense_trace/utilities/currency_formatter.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfService {
  // Obsidian OLED & Quantum Teal Palette (matching AppColor / AppTheme)
  static final _bgCanvas = PdfColor.fromHex('#131313');
  static final _surfaceLowest = PdfColor.fromHex('#0E0E0E');
  static final _surfaceLow = PdfColor.fromHex('#1C1B1B');
  static final _surface = PdfColor.fromHex('#201F1F');
  static final _surfaceHigh = PdfColor.fromHex('#2A2A2A');
  static final _surfaceHighest = PdfColor.fromHex('#353534');

  static final _primary = PdfColor.fromHex('#4FDBC8');
  static final _primaryContainer = PdfColor.fromHex('#14B8A6');
  static final _secondary = PdfColor.fromHex('#44E2CD');
  static final _tertiary = PdfColor.fromHex('#FFB2B9');
  static final _tertiaryContainer = PdfColor.fromHex('#FF7A8C');
  static final _error = PdfColor.fromHex('#FFB4AB');

  static final _onSurface = PdfColor.fromHex('#E5E2E1');
  static final _onSurfaceVariant = PdfColor.fromHex('#BBCAC6');
  static final _outline = PdfColor.fromHex('#859490');
  static final _outlineVariant = PdfColor.fromHex('#3C4947');

  static final _tealTint = PdfColor.fromHex('#142B28');
  static final _coralTint = PdfColor.fromHex('#2E1A1D');

  static Future<Uint8List> buildTransactionReportBytes({
    required List<Transaction> transactions,
    required double totalIncome,
    required double totalExpense,
    required double balance,
    String? reportTitle,
    String? currencySymbol,
  }) async {
    final rawSymbol = currencySymbol ?? CurrencyFormatter.symbol;
    pw.ThemeData theme;
    pw.Font? headingFont;
    bool usingAsciiFallback = false;

    try {
      final baseFont = await PdfGoogleFonts.interRegular()
          .timeout(const Duration(seconds: 5));
      final boldFont = await PdfGoogleFonts.interBold()
          .timeout(const Duration(seconds: 5));
      final outfitBold = await PdfGoogleFonts.outfitBold()
          .timeout(const Duration(seconds: 5));
      final symbolFallback = await PdfGoogleFonts.notoSansRegular()
          .timeout(const Duration(seconds: 5));

      final baseName = baseFont.fontName.toLowerCase();
      if (baseName.contains('helvetica') ||
          baseName.contains('times') ||
          baseName.contains('courier')) {
        usingAsciiFallback = true;
        theme = pw.ThemeData.base();
      } else {
        headingFont = outfitBold;
        theme = pw.ThemeData.withFont(
          base: baseFont,
          bold: boldFont,
          fontFallback: [symbolFallback],
        );
      }
    } catch (e) {
      debugPrint('PdfService font download unavailable, using fallback: $e');
      theme = pw.ThemeData.base();
      usingAsciiFallback = true;
    }

    final activeSymbol =
        usingAsciiFallback ? _asciiFallbackSymbol(rawSymbol) : rawSymbol;

    final pdf = pw.Document(
      title: reportTitle ?? 'Expense Trace Statement',
      author: 'Expense Trace',
      theme: theme,
    );
    final dateFormat = DateFormat('dd MMM yyyy');
    final generatedDate = dateFormat.format(DateTime.now());

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(28, 30, 28, 36),
          theme: theme,
          buildBackground: (context) => pw.FullPage(
            ignoreMargins: true,
            child: pw.Container(
              color: _bgCanvas,
              child: pw.Column(
                children: [
                  pw.Container(
                    height: 3.5,
                    color: _primary,
                  ),
                ],
              ),
            ),
          ),
        ),
        footer: (context) => _buildFooter(context, generatedDate),
        build: (pw.Context context) {
          return [
            _buildHeader(
              generatedDate,
              reportTitle,
              transactions.length,
              headingFont,
            ),
            pw.SizedBox(height: 18),
            _buildSummaryCards(
              totalIncome,
              totalExpense,
              balance,
              activeSymbol,
              headingFont,
            ),
            pw.SizedBox(height: 22),
            ..._buildCategorySection(
              transactions,
              totalExpense,
              activeSymbol,
              headingFont,
            ),
            pw.SizedBox(height: 22),
            ..._buildTransactionSection(
              transactions,
              dateFormat,
              activeSymbol,
              headingFont,
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  static String _asciiFallbackSymbol(String symbol) {
    final trimmed = symbol.trim();
    switch (trimmed) {
      case '₹':
        return 'INR ';
      case '€':
        return 'EUR ';
      case '£':
        return 'GBP ';
      case '¥':
        return 'JPY ';
      default:
        return symbol;
    }
  }

  static String _formatAmount(
    double value,
    String symbol, {
    bool showPlus = false,
  }) {
    final absVal = value.abs();
    final numStr = absVal % 1 == 0
        ? NumberFormat('#,##0').format(absVal)
        : NumberFormat('#,##0.00').format(absVal);
    final sign = value < 0 ? '-' : (showPlus && value > 0 ? '+' : '');
    return '$sign$symbol$numStr';
  }

  static Future<void> exportTransactionReport({
    required List<Transaction> transactions,
    required double totalIncome,
    required double totalExpense,
    required double balance,
    String? reportTitle,
    String? currencySymbol,
    bool isShare = false,
  }) async {
    final pdfBytes = await buildTransactionReportBytes(
      transactions: transactions,
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      balance: balance,
      reportTitle: reportTitle,
      currencySymbol: currencySymbol,
    );

    if (isShare) {
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'Expense_Report_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
    } else {
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdfBytes,
        name: 'Expense_Report_${DateTime.now().millisecondsSinceEpoch}',
      );
    }
  }

  static pw.Widget _buildHeader(
    String date,
    String? title,
    int txCount,
    pw.Font? headingFont,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: _surfaceLow,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(12)),
        border: pw.Border.all(color: _outlineVariant, width: 0.8),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Container(
                  width: 34,
                  height: 34,
                  decoration: pw.BoxDecoration(
                    color: _surfaceHigh,
                    borderRadius:
                        const pw.BorderRadius.all(pw.Radius.circular(9)),
                    border: pw.Border.all(color: _primary, width: 1.2),
                  ),
                  alignment: pw.Alignment.center,
                  child: pw.Text(
                    'ET',
                    style: pw.TextStyle(
                      font: headingFont,
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                      color: _primary,
                    ),
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        children: [
                          pw.Text(
                            'EXPENSE TRACE',
                            style: pw.TextStyle(
                              font: headingFont,
                              fontSize: 18,
                              fontWeight: pw.FontWeight.bold,
                              color: _onSurface,
                              letterSpacing: 0.8,
                            ),
                          ),
                          pw.SizedBox(width: 8),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: pw.BoxDecoration(
                              color: _tealTint,
                              borderRadius: const pw.BorderRadius.all(
                                  pw.Radius.circular(4)),
                              border: pw.Border.all(
                                  color: _primaryContainer, width: 0.6),
                            ),
                            child: pw.Text(
                              'STATEMENT',
                              style: pw.TextStyle(
                                fontSize: 7,
                                fontWeight: pw.FontWeight.bold,
                                color: _primary,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        title ?? 'Financial Statement Report',
                        style: pw.TextStyle(
                          fontSize: 10,
                          color: _onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 12),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: pw.BoxDecoration(
              color: _surfaceLowest,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
              border: pw.Border.all(color: _outlineVariant, width: 0.6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'GENERATED ON',
                  style: pw.TextStyle(
                    fontSize: 7,
                    color: _outline,
                    letterSpacing: 0.7,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  date,
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: _onSurface,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  '$txCount ${txCount == 1 ? 'Entry' : 'Entries'}',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: _primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSummaryCards(
    double income,
    double expense,
    double balance,
    String symbol,
    pw.Font? headingFont,
  ) {
    final balanceColor = balance >= 0 ? _secondary : _error;
    final balanceSub = balance >= 0 ? 'NET SURPLUS' : 'NET DEFICIT';

    return pw.Row(
      children: [
        pw.Expanded(
          child: _summaryCard(
            title: 'TOTAL INCOME',
            amount: _formatAmount(income, symbol, showPlus: true),
            subtitle: 'Inflow recorded',
            accentColor: _primary,
            headingFont: headingFont,
          ),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: _summaryCard(
            title: 'TOTAL EXPENSE',
            amount: _formatAmount(-expense.abs(), symbol),
            subtitle: 'Outflow recorded',
            accentColor: _tertiary,
            headingFont: headingFont,
          ),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: _summaryCard(
            title: 'NET BALANCE',
            amount: _formatAmount(balance, symbol),
            subtitle: balanceSub,
            accentColor: balanceColor,
            headingFont: headingFont,
          ),
        ),
      ],
    );
  }

  static pw.Widget _summaryCard({
    required String title,
    required String amount,
    required String subtitle,
    required PdfColor accentColor,
    required pw.Font? headingFont,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: _surfaceLow,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
        border: pw.Border.all(color: _outlineVariant, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            children: [
              pw.Container(
                width: 6,
                height: 6,
                decoration: pw.BoxDecoration(
                  color: accentColor,
                  shape: pw.BoxShape.circle,
                ),
              ),
              pw.SizedBox(width: 5),
              pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                  color: _onSurfaceVariant,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            amount,
            style: pw.TextStyle(
              font: headingFont,
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: accentColor,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            subtitle,
            style: pw.TextStyle(
              fontSize: 7.5,
              color: _outline,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSectionTitle(
    String kicker,
    String title,
    pw.Font? headingFont,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          kicker,
          style: pw.TextStyle(
            fontSize: 7.5,
            fontWeight: pw.FontWeight.bold,
            color: _primary,
            letterSpacing: 1.0,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          title,
          style: pw.TextStyle(
            font: headingFont,
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
            color: _onSurface,
          ),
        ),
      ],
    );
  }

  static List<pw.Widget> _buildCategorySection(
    List<Transaction> transactions,
    double totalExpense,
    String symbol,
    pw.Font? headingFont,
  ) {
    final expenses =
        transactions.where((tx) => tx.type == TransactionType.expense).toList();

    final header = _buildSectionTitle(
      'DISTRIBUTION',
      'Spending by Category',
      headingFont,
    );

    if (expenses.isEmpty) {
      return [
        header,
        pw.SizedBox(height: 10),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(
            color: _surfaceLow,
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
            border: pw.Border.all(color: _outlineVariant, width: 0.7),
          ),
          child: pw.Text(
            'No expense transactions recorded in this period.',
            style: pw.TextStyle(fontSize: 9.5, color: _outline),
          ),
        ),
      ];
    }

    final totals = <String, double>{};
    final counts = <String, int>{};
    for (final tx in expenses) {
      final key = tx.categoryLabel.toUpperCase();
      totals[key] = (totals[key] ?? 0) + tx.amount;
      counts[key] = (counts[key] ?? 0) + 1;
    }

    final data = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final barPalette = [
      _primary,
      _secondary,
      _primaryContainer,
      _tertiary,
      _tertiaryContainer,
    ];

    return [
      header,
      pw.SizedBox(height: 10),
      pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: _surfaceLow,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
          border: pw.Border.all(color: _outlineVariant, width: 0.8),
        ),
        child: pw.Column(
          children: List.generate(data.length, (i) {
            final entry = data[i];
            final ratio =
                totalExpense > 0 ? (entry.value / totalExpense).clamp(0.0, 1.0) : 0.0;
            final pctStr = '${(ratio * 100).toStringAsFixed(1)}%';
            final count = counts[entry.key] ?? 1;
            final barColor = barPalette[i % barPalette.length];

            return pw.Padding(
              padding: pw.EdgeInsets.only(bottom: i == data.length - 1 ? 0 : 10),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Row(
                        children: [
                          pw.Container(
                            width: 7,
                            height: 7,
                            decoration: pw.BoxDecoration(
                              color: barColor,
                              shape: pw.BoxShape.circle,
                            ),
                          ),
                          pw.SizedBox(width: 6),
                          pw.Text(
                            entry.key,
                            style: pw.TextStyle(
                              fontSize: 9.5,
                              fontWeight: pw.FontWeight.bold,
                              color: _onSurface,
                            ),
                          ),
                          pw.SizedBox(width: 6),
                          pw.Text(
                            '($count ${count == 1 ? 'txn' : 'txns'})',
                            style: pw.TextStyle(
                              fontSize: 8,
                              color: _outline,
                            ),
                          ),
                        ],
                      ),
                      pw.Row(
                        children: [
                          pw.Text(
                            _formatAmount(entry.value, symbol),
                            style: pw.TextStyle(
                              font: headingFont,
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: _onSurface,
                            ),
                          ),
                          pw.SizedBox(width: 8),
                          pw.Container(
                            width: 40,
                            alignment: pw.Alignment.centerRight,
                            child: pw.Text(
                              pctStr,
                              style: pw.TextStyle(
                                fontSize: 8.5,
                                fontWeight: pw.FontWeight.bold,
                                color: barColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 5),
                  pw.LayoutBuilder(
                    builder: (context, constraints) {
                      final totalWidth = constraints?.maxWidth ?? 480;
                      final fillWidth =
                          (totalWidth * ratio).clamp(ratio > 0 ? 4.0 : 0.0, totalWidth);
                      return pw.Stack(
                        children: [
                          pw.Container(
                            width: totalWidth,
                            height: 5,
                            decoration: pw.BoxDecoration(
                              color: _surfaceHighest,
                              borderRadius: const pw.BorderRadius.all(
                                  pw.Radius.circular(2)),
                            ),
                          ),
                          if (fillWidth > 0)
                            pw.Container(
                              width: fillWidth,
                              height: 5,
                              decoration: pw.BoxDecoration(
                                color: barColor,
                                borderRadius: const pw.BorderRadius.all(
                                    pw.Radius.circular(2)),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    ];
  }

  static List<pw.Widget> _buildTransactionSection(
    List<Transaction> transactions,
    DateFormat format,
    String symbol,
    pw.Font? headingFont,
  ) {
    final header = _buildSectionTitle(
      'ACTIVITY ARCHIVE',
      'Detailed Transactions',
      headingFont,
    );

    final rows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        decoration: pw.BoxDecoration(
          color: _surfaceHigh,
          border: pw.Border(
            bottom: pw.BorderSide(color: _primaryContainer, width: 1.0),
          ),
        ),
        children: [
          _tableHeaderCell('DATE'),
          _tableHeaderCell('TITLE'),
          _tableHeaderCell('CATEGORY'),
          _tableHeaderCell('METHOD', align: pw.TextAlign.center),
          _tableHeaderCell('TYPE', align: pw.TextAlign.center),
          _tableHeaderCell('AMOUNT', align: pw.TextAlign.right),
        ],
      ),
    ];

    for (int i = 0; i < transactions.length; i++) {
      final tx = transactions[i];
      final isIncome = tx.type == TransactionType.income;
      final rowBg = i.isEven ? _surfaceLow : _surface;
      final amountText = isIncome
          ? _formatAmount(tx.amount, symbol, showPlus: true)
          : _formatAmount(-tx.amount.abs(), symbol);

      rows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: rowBg,
            border: pw.Border(
              bottom: pw.BorderSide(color: _outlineVariant, width: 0.4),
            ),
          ),
          children: [
            _tableCell(
              format.format(tx.date),
              color: _onSurfaceVariant,
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    tx.title,
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: _onSurface,
                    ),
                  ),
                  if (tx.notes != null && tx.notes!.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 1.5),
                    pw.Text(
                      tx.notes!.trim(),
                      style: pw.TextStyle(
                        fontSize: 7.5,
                        color: _outline,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            _tableCell(
              tx.categoryLabel.toUpperCase(),
              color: _onSurfaceVariant,
              fontSize: 8,
            ),
            _tableCell(
              tx.paymentType.name.toUpperCase(),
              color: _outline,
              align: pw.TextAlign.center,
              fontSize: 8,
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: pw.Center(
                child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: pw.BoxDecoration(
                    color: isIncome ? _tealTint : _coralTint,
                    borderRadius:
                        const pw.BorderRadius.all(pw.Radius.circular(4)),
                    border: pw.Border.all(
                      color: isIncome ? _primaryContainer : _tertiaryContainer,
                      width: 0.5,
                    ),
                  ),
                  child: pw.Text(
                    tx.type.name.toUpperCase(),
                    style: pw.TextStyle(
                      fontSize: 7,
                      fontWeight: pw.FontWeight.bold,
                      color: isIncome ? _primary : _tertiary,
                    ),
                  ),
                ),
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: pw.Text(
                amountText,
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  font: headingFont,
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: isIncome ? _primary : _tertiary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return [
      header,
      pw.SizedBox(height: 10),
      pw.Table(
        columnWidths: const {
          0: pw.FixedColumnWidth(72),
          1: pw.FlexColumnWidth(2.2),
          2: pw.FixedColumnWidth(78),
          3: pw.FixedColumnWidth(52),
          4: pw.FixedColumnWidth(62),
          5: pw.FixedColumnWidth(78),
        },
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        children: rows,
      ),
    ];
  }

  static pw.Widget _tableHeaderCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 7.5,
          fontWeight: pw.FontWeight.bold,
          color: _onSurface,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  static pw.Widget _tableCell(
    String text, {
    required PdfColor color,
    pw.TextAlign align = pw.TextAlign.left,
    double fontSize = 8.5,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: fontSize,
          color: color,
        ),
      ),
    );
  }

  static pw.Widget _buildFooter(pw.Context context, String generatedDate) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: _outlineVariant, width: 0.5),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Expense Trace | On-Device Financial Statement | $generatedDate',
            style: pw.TextStyle(fontSize: 7.5, color: _outline),
          ),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: _onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
