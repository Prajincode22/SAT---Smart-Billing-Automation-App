import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:xml/xml.dart';
import 'models.dart';

class DatasetExtractor {
  static final Set<String> _ignoredPhrases = {
    'sri angalamman traders', '19/1 voc nagar 3rd street', 'ranganathapuram extn',
    'kongu main road', 'tiruppur', 'gstin', 'reverse charges', 'invoice no',
    'invoice date', 'bill to party', 'delivery to party', 'name', 'address',
    'state', 'tamilnadu', 'code', 'sl.', 'no.', 'sl. no.', 'sl.no.', 's.no',
    'sno', 'product', 'description', 'product description', 'product name',
    'products', 'item', 'items', 'item name', 'particulars', 'hsn', 'sac',
    'hsn / sac', 'hsn/sac', 'qty', 'quantity', 'gst', 'rate', 'price',
    'gross', 'amount', 'gross amount', 'tax', 'tax amount', 'total',
    'value', 'total value', 'cgst', 'sgst', 'igst', 'total tax amount',
    'total gross amount', 'total invoice value', 'roundoff value',
    'total invoice amount in words', 'authorised signatory',
    'for sri angalamman traders', 'rupees only',
  };

  static Future<List<ProductCatalogItem>> extractFromFile(
    String extension,
    Uint8List bytes,
  ) async {
    final ext = extension.toLowerCase().trim();
    List<ProductCatalogItem> rawItems = [];

    if (ext == 'xlsx' || ext == 'xls') {
      rawItems = _extractFromExcel(bytes);
    } else if (ext == 'pdf') {
      rawItems = _extractFromPdf(bytes);
    } else if (ext == 'docx' || ext == 'doc') {
      rawItems = _extractFromWord(bytes);
    }

    final Set<String> seen = {};
    final List<ProductCatalogItem> deduplicated = [];

    for (final item in rawItems) {
      if (_isValidProductName(item.name)) {
        final key = item.uniqueKey;
        if (!seen.contains(key)) {
          seen.add(key);
          deduplicated.add(item);
        }
      }
    }

    return deduplicated;
  }

  static List<ProductCatalogItem> _extractFromExcel(Uint8List bytes) {
    final List<ProductCatalogItem> results = [];
    final excel = Excel.decodeBytes(bytes);

    for (final table in excel.tables.keys) {
      final sheet = excel.tables[table];
      if (sheet == null) continue;

      int? productColIndex;
      int? hsnColIndex;
      int? gstColIndex;
      int? rateColIndex;
      int startRow = 0;

      for (int r = 0; r < sheet.maxRows && r < 25; r++) {
        final row = sheet.rows[r];
        for (int c = 0; c < row.length; c++) {
          final val = row[c]?.value?.toString().trim().toLowerCase() ?? '';
          if (val == 'product' || val == 'product description' ||
              val == 'product name' || val == 'item name' || val == 'particulars') {
            productColIndex = c;
            startRow = r + 1;
          } else if (val.contains('hsn') || val.contains('sac')) {
            hsnColIndex = c;
          } else if (val == 'gst' || val.contains('gst %')) {
            gstColIndex = c;
          } else if (val == 'rate' || val == 'price') {
            rateColIndex = c;
          }
        }
        if (productColIndex != null) break;
      }

      if (productColIndex == null) {
        startRow = 16;
        productColIndex = 1;
        hsnColIndex = 3;
        gstColIndex = 5;
        rateColIndex = 6;
      }

      for (int r = startRow; r < sheet.maxRows; r++) {
        if (r >= sheet.rows.length) break;
        final row = sheet.rows[r];
        if (productColIndex >= row.length) continue;

        final rawProduct = row[productColIndex]?.value?.toString().trim() ?? '';
        final cleanedProduct = _cleanCandidate(rawProduct);

        if (!_isValidProductName(cleanedProduct)) {
          if (cleanedProduct.toLowerCase() == 'total') break;
          continue;
        }

        String hsn = '';
        if (hsnColIndex != null && hsnColIndex < row.length) {
          final hVal = row[hsnColIndex]?.value?.toString().trim() ?? '';
          hsn = hVal.replaceAll(RegExp(r'\.0$'), '');
        }

        double gst = 18.0;
        if (gstColIndex != null && gstColIndex < row.length) {
          final gVal = row[gstColIndex]?.value?.toString().trim() ?? '';
          if (gVal.contains('%')) {
            gst = double.tryParse(gVal.replaceAll('%', '').trim()) ?? 18.0;
          } else {
            final parsed = double.tryParse(gVal);
            if (parsed != null) {
              gst = parsed < 1.0 ? (parsed * 100).roundToDouble() : parsed;
            }
          }
        }

        double rate = 0.0;
        if (rateColIndex != null && rateColIndex < row.length) {
          final rVal = row[rateColIndex]?.value?.toString().trim() ?? '';
          rate = double.tryParse(rVal) ?? 0.0;
        }

        results.add(ProductCatalogItem(
          name: cleanedProduct,
          hsnSac: hsn,
          gstPercent: gst,
          defaultRate: rate,
        ));
      }
    }
    return results;
  }

  static List<ProductCatalogItem> _extractFromPdf(Uint8List bytes) {
    final List<ProductCatalogItem> results = [];
    final PdfDocument document = PdfDocument(inputBytes: bytes);
    final String text = PdfTextExtractor(document).extractText();
    document.dispose();

    final lines = text.split(RegExp(r'[\r\n]+'));
    for (var line in lines) {
      var trimmed = line.trim();
      if (trimmed.isEmpty) continue;

      final rowMatch = RegExp(
        r'^\d+\s+([A-Za-z0-9\s\(\)\-\*\/\.]+?)\s+(\d{4})\s+\d+\s+(\d+)%\s+([\d\.]+)',
      ).firstMatch(trimmed);

      if (rowMatch != null) {
        results.add(ProductCatalogItem(
          name: rowMatch.group(1)!.trim(),
          hsnSac: rowMatch.group(2)!.trim(),
          gstPercent: double.tryParse(rowMatch.group(3)!) ?? 18.0,
          defaultRate: double.tryParse(rowMatch.group(4)!) ?? 0.0,
        ));
      } else {
        final clean = _cleanCandidate(trimmed);
        if (_isValidProductName(clean)) {
          results.add(ProductCatalogItem(name: clean, hsnSac: '', gstPercent: 18.0, defaultRate: 0.0));
        }
      }
    }
    return results;
  }

  static List<ProductCatalogItem> _extractFromWord(Uint8List bytes) {
    final List<ProductCatalogItem> results = [];
    if (bytes.length > 4 && bytes[0] == 0x50 && bytes[1] == 0x4B) {
      try {
        final archive = ZipDecoder().decodeBytes(bytes);
        for (final file in archive) {
          if (file.name == 'word/document.xml' && file.isFile) {
            final xmlStr = utf8.decode(file.content as List<int>, allowMalformed: true);
            final xmlDoc = XmlDocument.parse(xmlStr);

            for (final p in xmlDoc.findAllElements('w:p')) {
              final paragraphText = p.findAllElements('w:t').map((e) => e.innerText).join('').trim();
              final clean = _cleanCandidate(paragraphText);
              if (_isValidProductName(clean)) {
                results.add(ProductCatalogItem(name: clean, hsnSac: '', gstPercent: 18.0, defaultRate: 0.0));
              }
            }
            return results;
          }
        }
      } catch (_) {}
    }

    final content = utf8.decode(bytes, allowMalformed: true);
    final cellMatches = RegExp(r'<(?:td|p|div|li)[^>]*>(.*?)<\/(?:td|p|div|li)>', caseSensitive: false, dotAll: true).allMatches(content);
    for (final m in cellMatches) {
      final stripped = m.group(1)!.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll('&nbsp;', ' ').replaceAll('&amp;', '&').trim();
      final clean = _cleanCandidate(stripped);
      if (_isValidProductName(clean)) {
        results.add(ProductCatalogItem(name: clean, hsnSac: '', gstPercent: 18.0, defaultRate: 0.0));
      }
    }
    return results;
  }

  static String _cleanCandidate(String raw) {
    var s = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    s = s.replaceFirst(RegExp(r'^\d+[\.\)\-]\s*'), '');
    return s.trim();
  }

  static bool _isValidProductName(String s) {
    if (s.length < 2 || s.length > 70) return false;
    final lower = s.toLowerCase();
    if (!RegExp(r'[a-zA-Z]').hasMatch(s)) return false;
    if (RegExp(r'^[\d\.,\s₹%\/\-]+$').hasMatch(s)) return false;
    if (_ignoredPhrases.contains(lower)) return false;
    for (final phrase in _ignoredPhrases) {
      if (phrase.length > 4 && lower.startsWith(phrase)) return false;
    }
    if (lower.endsWith('rupees only') || lower.contains('thousand') || lower.contains('hundred and')) {
      return false;
    }
    return true;
  }
}