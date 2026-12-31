import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';

class BillScanResult {
  final double? amount;
  final String? title;
  final String category;
  final DateTime? date;
  final String? imagePath;

  BillScanResult({
    this.amount,
    this.title,
    this.category = 'Others',
    this.date,
    this.imagePath,
  });
}

class _AmountCandidate {
  final double value;
  final double height;
  final bool hasCurrency;
  final bool isStandalone;
  final bool hasContextPenalty;

  _AmountCandidate({
    required this.value,
    required this.height,
    this.hasCurrency = false,
    this.isStandalone = false,
    this.hasContextPenalty = false,
  });

  double get score {
    double s = height * 2; // Font size is the primary indicator
    if (hasCurrency) s += 200; // Currency symbol is very strong
    if (isStandalone) s += 100; // Standalone numbers are better than sentences
    if (hasContextPenalty) s -= 1000; // Negative context (Bank, ID) is a killer
    return s;
  }
}

class OcrService {
  final _picker = ImagePicker();
  TextRecognizer? _textRecognizer;
  String? lastError;

  TextRecognizer get _recognizer =>
      _textRecognizer ??= TextRecognizer(script: TextRecognitionScript.latin);

  bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static const Map<String, List<String>> _categoryKeywords = {
    'Food': [
      'restaurant',
      'cafe',
      'coffee',
      'starbucks',
      'zomato',
      'swiggy',
      'dominos',
      'pizza',
      'burger',
      'kfc',
      'mcdonald',
      'bakery',
      'bistro',
      'diner',
      'food',
      'biryani',
      'chai',
      'tea',
      'kitchen',
      'grocery',
      'supermarket',
      'blinkit',
      'zepto',
      'instamart',
      'bigbasket',
    ],
    'Transportation': [
      'uber',
      'ola',
      'rapido',
      'metro',
      'irctc',
      'railway',
      'flight',
      'airline',
      'indigo',
      'fuel',
      'petrol',
      'diesel',
      'shell',
      'hpcl',
      'bpcl',
      'iocl',
      'parking',
      'toll',
      'fastag',
      'cab',
      'taxi',
      'bus',
      'transport',
    ],
    'Entertainment': [
      'netflix',
      'spotify',
      'prime video',
      'hotstar',
      'bookmyshow',
      'pvr',
      'inox',
      'cinema',
      'movie',
      'theatre',
      'theater',
      'gaming',
      'steam',
      'playstation',
      'concert',
      'ticket',
      'lounge',
    ],
    'Utilities': [
      'electricity',
      'water bill',
      'gas bill',
      'broadband',
      'wifi',
      'fiber',
      'airtel',
      'jio',
      'vodafone',
      'bsnl',
      'recharge',
      'utility',
      'power',
      'bescom',
      'tata power',
      'cylinder',
    ],
    'Shopping': [
      'amazon',
      'flipkart',
      'myntra',
      'ajio',
      'nykaa',
      'zara',
      'uniqlo',
      'mall',
      'store',
      'retail',
      'apparel',
      'fashion',
      'footwear',
      'shoes',
      'electronics',
      'croma',
      'reliance digital',
      'ikea',
      'dmart',
    ],
    'Health': [
      'pharmacy',
      'medical',
      'hospital',
      'clinic',
      'apollo',
      'medplus',
      'pharmeasy',
      '1mg',
      'netmeds',
      'doctor',
      'dental',
      'diagnostic',
      'pathology',
      'health',
      'wellness',
      'gym',
      'fitness',
    ],
    'Education': [
      'udemy',
      'coursera',
      'stationery',
      'book',
      'school',
      'college',
      'university',
      'tuition',
      'course',
      'exam',
      'academy',
      'library',
    ],
  };

  /// Infers an expense category from OCR text and merchant title.
  static String inferCategory(String text, {String? title}) {
    final haystack = '${title ?? ''} $text'.toLowerCase();
    for (final entry in _categoryKeywords.entries) {
      for (final keyword in entry.value) {
        final pattern = RegExp(r'\b' + RegExp.escape(keyword) + r'\b');
        if (pattern.hasMatch(haystack)) {
          return entry.key;
        }
      }
    }
    return 'Others';
  }

  Future<BillScanResult?> scanBill({bool autoCategorize = true}) async {
    return _pickAndProcess(ImageSource.camera, autoCategorize: autoCategorize);
  }

  Future<BillScanResult?> pickFromGallery({bool autoCategorize = true}) async {
    return _pickAndProcess(ImageSource.gallery, autoCategorize: autoCategorize);
  }

  Future<BillScanResult?> _pickAndProcess(
    ImageSource source, {
    required bool autoCategorize,
  }) async {
    lastError = null;
    if (!isSupportedPlatform) {
      lastError = 'On-device receipt OCR is supported on Android and iOS.';
      return null;
    }

    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );

      if (image == null) return null;

      final inputImage = InputImage.fromFilePath(image.path);
      final RecognizedText recognizedText =
          await _recognizer.processImage(inputImage);

      return _parseRecognizedText(
        recognizedText,
        imagePath: image.path,
        autoCategorize: autoCategorize,
      );
    } catch (e) {
      debugPrint("OCR Error: $e");
      lastError = 'Unable to process receipt image.';
      return null;
    }
  }

  BillScanResult _parseRecognizedText(
    RecognizedText recognizedText, {
    String? imagePath,
    bool autoCategorize = true,
  }) {
    if (recognizedText.text.isEmpty) return BillScanResult(imagePath: imagePath);

    final lines = <({String text, double height})>[];
    for (final block in recognizedText.blocks) {
      for (final line in block.lines) {
        lines.add((text: line.text.trim(), height: line.boundingBox.height));
      }
    }

    return parseReceiptLines(
      lines,
      fullText: recognizedText.text,
      imagePath: imagePath,
      autoCategorize: autoCategorize,
    );
  }

  @visibleForTesting
  static BillScanResult parseReceiptLines(
    List<({String text, double height})> lines, {
    String fullText = '',
    String? imagePath,
    bool autoCategorize = true,
  }) {
    final resolvedFullText =
        fullText.isNotEmpty ? fullText : lines.map((l) => l.text).join('\n');
    if (resolvedFullText.trim().isEmpty) {
      return BillScanResult(imagePath: imagePath);
    }

    String? title;
    double? amount;
    final List<_AmountCandidate> candidates = [];

    final currencyPattern = RegExp(r'₹|Rs|RS|INR|\$|€|£|¥');
    final genericNumberPattern = RegExp(
      r'(?:\d{1,3}(?:,\d{3})+|\d{1,2}(?:,\d{2})+,\d{3})(?:\.\d{1,2})?|\d+(?:[.,]\d{1,2})?',
    );
    final thousandsCommaPattern = RegExp(r',\d{3}(?:$|\.)');
    final contextPenaltyPattern = RegExp(
      r'bank|account|a/c|ending|id|mobile|card|xxx',
      caseSensitive: false,
    );
    final upiTitleKeywords = RegExp(
      r'paid to|sent to|to ',
      caseSensitive: false,
    );

    final List<String> allLines = [];

    for (final line in lines) {
      final lineText = line.text.trim();
      if (lineText.isEmpty) continue;
      allLines.add(lineText);

      // --- Amount Parsing Logic ---
      final matches = genericNumberPattern.allMatches(lineText);
      for (final m in matches) {
        final raw = m.group(0)!;
        final valStr = thousandsCommaPattern.hasMatch(raw)
            ? raw.replaceAll(',', '')
            : raw.replaceAll(',', '.');

        // Noise filter: Transaction IDs (10+ digits)
        if (valStr.replaceAll('.', '').length >= 10) continue;

        final val = double.tryParse(valStr);
        if (val != null && val > 0) {
          final hasCurrency = currencyPattern.hasMatch(lineText) ||
              (lineText.length < 5 &&
                  resolvedFullText.contains(RegExp(r'₹|Rs')));

          final isStandalone = lineText.length < 15;
          final hasContextPenalty = contextPenaltyPattern.hasMatch(lineText);

          // Penalize standalone integer years (2024-2030) unless tagged with currency
          final isYear = val >= 2024 &&
              val <= 2030 &&
              !hasCurrency &&
              val == val.roundToDouble();

          candidates.add(_AmountCandidate(
            value: val,
            height: line.height,
            hasCurrency: hasCurrency,
            isStandalone: isStandalone,
            hasContextPenalty: hasContextPenalty || isYear,
          ));
        }
      }
    }

    // --- Title Parsing Logic ---
    for (int i = 0; i < allLines.length; i++) {
      if (upiTitleKeywords.hasMatch(allLines[i])) {
        String potentialTitle =
            allLines[i].replaceFirst(upiTitleKeywords, '').trim();
        if (potentialTitle.isEmpty && i + 1 < allLines.length) {
          potentialTitle = allLines[i + 1];
        }
        if (potentialTitle.isNotEmpty && potentialTitle.length > 2) {
          title = potentialTitle;
          break;
        }
      }
    }

    // Fallback title
    if (title == null) {
      for (final line in allLines) {
        if (line.length > 5 &&
            !RegExp(r'^\d+$').hasMatch(line) &&
            !line.toLowerCase().contains("payment")) {
          title = line;
          break;
        }
      }
    }

    // --- Select Best Amount ---
    if (candidates.isNotEmpty) {
      candidates.sort((a, b) => b.score.compareTo(a.score));
      amount = candidates.first.value;
    }

    final category = autoCategorize
        ? inferCategory(resolvedFullText, title: title)
        : 'Others';

    return BillScanResult(
      amount: amount,
      title: title,
      category: category,
      date: DateTime.now(),
      imagePath: imagePath,
    );
  }

  void dispose() {
    _textRecognizer?.close();
  }
}
