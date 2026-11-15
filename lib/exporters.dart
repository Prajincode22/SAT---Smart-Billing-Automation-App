import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'models.dart';

class BillExporter {
  static Future<String> _saveToLocation({
    required String name,
    required String ext,
    required Uint8List bytes,
    required MimeType mimeType,
    String? customDirectory,
  }) async {
    if (customDirectory != null &&
        customDirectory.trim().isNotEmpty &&
        !customDirectory.startsWith('content://')) {
      try {
        final dir = Directory(customDirectory);
        if (await dir.exists()) {
          final sep = Platform.pathSeparator;
          final fullPath = '${dir.path}$sep$name.$ext';
          final file = File(fullPath);
          await file.writeAsBytes(bytes);
          return fullPath;
        }
      } catch (_) {}
    }

    if (Platform.isAndroid) {
      try {
        final dlDir = Directory('/storage/emulated/0/Download/Sat bills');
        if (!await dlDir.exists()) {
          await dlDir.create(recursive: true);
        }
        final fullPath = '${dlDir.path}/$name.$ext';
        final file = File(fullPath);
        await file.writeAsBytes(bytes);
        return fullPath;
      } catch (_) {}
    }

    if (Platform.isAndroid || Platform.isIOS) {
      final savedPath = await FileSaver.instance.saveAs(
        name: name,
        bytes: bytes,
        fileExtension: ext,
        mimeType: mimeType,
      );
      if (savedPath != null && savedPath.isNotEmpty) {
        return savedPath;
      }
    }

    return await FileSaver.instance.saveFile(
      name: name,
      bytes: bytes,
      fileExtension: ext,
      mimeType: mimeType,
    );
  }

  static Future<String> exportPdf(InvoiceData inv, {String? targetDirectory}) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (context) => [
          pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black, width: 1.5),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.SizedBox(height: 6),
                pw.Text(
                  inv.shopName,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(inv.shopAddr1, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 9.5)),
                pw.Text(inv.shopAddr2, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 9.5)),
                pw.Text(inv.shopAddr3, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 9.5)),
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'GSTIN : ${inv.shopGstin}',
                        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text(
                        'PH.NO:${inv.shopPhone}',
                        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                pw.Table(
                  border: const pw.TableBorder(
                    top: pw.BorderSide(color: PdfColors.black, width: 1),
                    bottom: pw.BorderSide(color: PdfColors.black, width: 1),
                    horizontalInside: pw.BorderSide(color: PdfColors.black, width: 1),
                    verticalInside: pw.BorderSide(color: PdfColors.black, width: 1),
                  ),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(1),
                    1: const pw.FlexColumnWidth(1),
                  },
                  children: [
                    pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text('Reverse Charges (Y/N) : ${inv.reverseCharges}', style: const pw.TextStyle(fontSize: 9.5)),
                              pw.SizedBox(height: 8),
                              pw.Text('State : ${inv.sellerState}   Code : ${inv.sellerStateCode}', style: const pw.TextStyle(fontSize: 9.5)),
                            ],
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text('Invoice No : ${inv.invoiceNo}', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                              pw.SizedBox(height: 8),
                              pw.Text('Invoice Date : ${inv.invoiceDate}', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 3),
                          child: pw.Text('Bill to Party', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 9.5)),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 3),
                          child: pw.Text('Delivery to Party', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 9.5)),
                        ),
                      ],
                    ),
                    pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: _pdfPartyBlock(inv.billTo),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: _pdfPartyBlock(inv.deliveryTo),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.Table(
                  border: const pw.TableBorder(
                    verticalInside: pw.BorderSide(color: PdfColors.black, width: 1),
                    bottom: pw.BorderSide(color: PdfColors.black, width: 1),
                  ),
                  columnWidths: {
                    0: const pw.FixedColumnWidth(28),
                    1: const pw.FlexColumnWidth(3.2),
                    2: const pw.FixedColumnWidth(48),
                    3: const pw.FixedColumnWidth(36),
                    4: const pw.FixedColumnWidth(36),
                    5: const pw.FixedColumnWidth(55),
                    6: const pw.FixedColumnWidth(65),
                    7: const pw.FixedColumnWidth(60),
                    8: const pw.FixedColumnWidth(68),
                  },
                  children: [
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.black, width: 1)),
                      ),
                      children: [
                        _pdfTh('Sl.\nNo.'),
                        _pdfTh('Product\nDescription'),
                        _pdfTh('HSN /\nSAC'),
                        _pdfTh('Qty'),
                        _pdfTh('GST'),
                        _pdfTh('Rate'),
                        _pdfTh('Gross\nAmount'),
                        _pdfTh('Tax\nAmount'),
                        _pdfTh('Total\nValue'),
                      ],
                    ),
                    ...List.generate(inv.items.length, (index) {
                      final item = inv.items[index];
                      return pw.TableRow(
                        children: [
                          _pdfTd('${index + 1}', align: pw.TextAlign.center),
                          _pdfTd(item.productDescription),
                          _pdfTd(item.hsnSac, align: pw.TextAlign.center),
                          _pdfTd('${item.qty}', align: pw.TextAlign.center),
                          _pdfTd('${item.gstPercent.toInt()}%', align: pw.TextAlign.center),
                          _pdfTd(item.rate.toStringAsFixed(2), align: pw.TextAlign.right),
                          _pdfTd(item.grossAmount.toStringAsFixed(2), align: pw.TextAlign.right),
                          _pdfTd(item.taxAmount.toStringAsFixed(2), align: pw.TextAlign.right),
                          _pdfTd(item.totalValue.toStringAsFixed(2), align: pw.TextAlign.right),
                        ],
                      );
                    }),
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(top: pw.BorderSide(color: PdfColors.black, width: 1)),
                      ),
                      children: [
                        pw.SizedBox(),
                        _pdfTd('Total', align: pw.TextAlign.center, isBold: true),
                        pw.SizedBox(),
                        _pdfTd('${inv.totalQty}', align: pw.TextAlign.center, isBold: true),
                        pw.SizedBox(),
                        pw.SizedBox(),
                        pw.SizedBox(),
                        pw.SizedBox(),
                        _pdfTd(inv.totalInvoiceValue.toStringAsFixed(2), align: pw.TextAlign.right, isBold: true),
                      ],
                    ),
                  ],
                ),
                pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.black, width: 1),
                  columnWidths: {
                    0: const pw.FixedColumnWidth(55),
                    1: const pw.FlexColumnWidth(1),
                    2: const pw.FixedColumnWidth(55),
                    3: const pw.FlexColumnWidth(1),
                    4: const pw.FixedColumnWidth(55),
                    5: const pw.FlexColumnWidth(1),
                    6: const pw.FixedColumnWidth(65),
                  },
                  children: [
                    pw.TableRow(
                      children: [
                        pw.SizedBox(height: 15),
                        _pdfTd('CGST 2.5%', align: pw.TextAlign.center),
                        _pdfTd(inv.cgst2_5.toStringAsFixed(2), align: pw.TextAlign.right),
                        _pdfTd('CGST 6%', align: pw.TextAlign.center),
                        _pdfTd(inv.cgst6.toStringAsFixed(2), align: pw.TextAlign.right),
                        _pdfTd('CGST 9%', align: pw.TextAlign.center),
                        _pdfTd(inv.cgst9.toStringAsFixed(2), align: pw.TextAlign.right),
                      ],
                    ),
                    pw.TableRow(
                      children: [
                        pw.SizedBox(height: 15),
                        _pdfTd('SGST 2.5%', align: pw.TextAlign.center),
                        _pdfTd(inv.sgst2_5.toStringAsFixed(2), align: pw.TextAlign.right),
                        _pdfTd('SGST 6%', align: pw.TextAlign.center),
                        _pdfTd(inv.sgst6.toStringAsFixed(2), align: pw.TextAlign.right),
                        _pdfTd('SGST 9%', align: pw.TextAlign.center),
                        _pdfTd(inv.sgst9.toStringAsFixed(2), align: pw.TextAlign.right),
                      ],
                    ),
                  ],
                ),
                pw.Table(
                  border: const pw.TableBorder(
                    verticalInside: pw.BorderSide(color: PdfColors.black, width: 1),
                  ),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(5),
                    1: const pw.FlexColumnWidth(5),
                  },
                  defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
                  children: [
                    pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                            mainAxisAlignment: pw.MainAxisAlignment.center,
                            children: [
                              pw.Text(
                                'Total Invoice Amount in Words :',
                                textAlign: pw.TextAlign.center,
                                style: const pw.TextStyle(fontSize: 9.5),
                              ),
                              pw.SizedBox(height: 4),
                              pw.Text(
                                inv.amountInWords,
                                textAlign: pw.TextAlign.center,
                                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                              ),
                              pw.SizedBox(height: 8),
                              pw.Divider(color: PdfColors.black, thickness: 0.8, height: 1),
                              pw.SizedBox(height: 6),
                              pw.Text(
                                'Account Number - 7891041521\n'
                                'Account Name - SRI ANGALAMMAN TRADERS\n'
                                'Bank IFSC - IDIB000T041\n'
                                'Branch Name - TIRUPPUR',
                                textAlign: pw.TextAlign.left,
                                style: pw.TextStyle(
                                  fontSize: 9,
                                  fontWeight: pw.FontWeight.bold,
                                  lineSpacing: 2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.Column(
                          children: [
                            _pdfSummaryRow('Total Tax Amount', inv.totalTaxAmount.toStringAsFixed(2)),
                            _pdfSummaryRow('Total Gross Amount', inv.totalGrossAmount.toStringAsFixed(2)),
                            _pdfSummaryRow('Total Invoice Value', inv.totalInvoiceValue.toStringAsFixed(2), isBold: true),
                            _pdfSummaryRow('Roundoff Value', '${inv.roundoffValue}', isBold: true),
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                              child: pw.Column(
                                children: [
                                  pw.Text('For ${inv.shopName}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                                  pw.SizedBox(height: 24),
                                  pw.Text('Authorised Signatory', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final bytes = await doc.save();
    return _saveToLocation(
      name: 'Invoice_${inv.invoiceNo}',
      ext: 'pdf',
      bytes: bytes,
      mimeType: MimeType.pdf,
      customDirectory: targetDirectory,
    );
  }

  static pw.Widget _pdfPartyBlock(PartyDetail p) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Name : ${p.name}', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text('Address : ${p.addressLine1}', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
        if (p.city.trim().isNotEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(left: 42),
            child: pw.Text(p.city, style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
          ),
        pw.SizedBox(height: 4),
        pw.Text('State : ${p.state}   Code : ${p.stateCode}', style: const pw.TextStyle(fontSize: 9.5)),
      ],
    );
  }

  static pw.Widget _pdfTh(String label) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 3),
      child: pw.Text(
        label,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
      ),
    );
  }

  static pw.Widget _pdfTd(String text, {pw.TextAlign align = pw.TextAlign.left, bool isBold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5, horizontal: 4),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(fontSize: 9, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal),
      ),
    );
  }

  static pw.Widget _pdfSummaryRow(String label, String value, {bool isBold = false}) {
    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.black, width: 1)),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 3,
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 5),
              decoration: const pw.BoxDecoration(
                border: pw.Border(right: pw.BorderSide(color: PdfColors.black, width: 1)),
              ),
              child: pw.Text(label, style: pw.TextStyle(fontSize: 9.5, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal)),
            ),
          ),
          pw.Expanded(
            flex: 2,
            child: pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 5),
              child: pw.Text(
                value,
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(fontSize: 9.5, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Future<String> exportExcel(InvoiceData inv, {String? targetDirectory}) async {
    final excel = Excel.createExcel();
    final sheetName = excel.getDefaultSheet() ?? 'Sheet1';
    final sheet = excel[sheetName];

    sheet.setColumnWidth(0, 8);
    sheet.setColumnWidth(1, 34);
    sheet.setColumnWidth(2, 13);
    sheet.setColumnWidth(3, 9);
    sheet.setColumnWidth(4, 10);
    sheet.setColumnWidth(5, 13);
    sheet.setColumnWidth(6, 15);
    sheet.setColumnWidth(7, 14);
    sheet.setColumnWidth(8, 16);

    final thinBorder = Border(borderStyle: BorderStyle.Thin);

    CellStyle makeStyle({
      bool bold = false,
      int fontSize = 10,
      HorizontalAlign hAlign = HorizontalAlign.Left,
      VerticalAlign vAlign = VerticalAlign.Center,
      bool top = false,
      bool bottom = false,
      bool left = false,
      bool right = false,
      bool allBorders = false,
      TextWrapping? wrap,
    }) {
      return CellStyle(
        bold: bold,
        fontSize: fontSize,
        horizontalAlign: hAlign,
        verticalAlign: vAlign,
        textWrapping: wrap,
        topBorder: (allBorders || top) ? thinBorder : null,
        bottomBorder: (allBorders || bottom) ? thinBorder : null,
        leftBorder: (allBorders || left) ? thinBorder : null,
        rightBorder: (allBorders || right) ? thinBorder : null,
      );
    }

    void setBox(
      int r1,
      int c1,
      int r2,
      int c2,
      CellValue val, {
      bool bold = false,
      int fontSize = 10,
      HorizontalAlign hAlign = HorizontalAlign.Left,
      VerticalAlign vAlign = VerticalAlign.Center,
      bool top = false,
      bool bottom = false,
      bool left = false,
      bool right = false,
      bool allBorders = false,
      TextWrapping? wrap,
    }) {
      if (r1 != r2 || c1 != c2) {
        sheet.merge(
          CellIndex.indexByColumnRow(columnIndex: c1, rowIndex: r1),
          CellIndex.indexByColumnRow(columnIndex: c2, rowIndex: r2),
        );
      }
      for (int r = r1; r <= r2; r++) {
        for (int c = c1; c <= c2; c++) {
          final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r));
          if (r == r1 && c == c1) {
            cell.value = val;
          }
          cell.cellStyle = makeStyle(
            bold: bold,
            fontSize: fontSize,
            hAlign: hAlign,
            vAlign: vAlign,
            top: allBorders || (top && r == r1),
            bottom: allBorders || (bottom && r == r2),
            left: allBorders || (left && c == c1),
            right: allBorders || (right && c == c2),
            wrap: wrap,
          );
        }
      }
    }

    int r = 0;

    setBox(r, 0, r, 8, TextCellValue(inv.shopName), bold: true, fontSize: 16, hAlign: HorizontalAlign.Center, top: true, left: true, right: true);
    r++;
    setBox(r, 0, r, 8, TextCellValue(inv.shopAddr1), fontSize: 10, hAlign: HorizontalAlign.Center, left: true, right: true);
    r++;
    setBox(r, 0, r, 8, TextCellValue(inv.shopAddr2), fontSize: 10, hAlign: HorizontalAlign.Center, left: true, right: true);
    r++;
    setBox(r, 0, r, 8, TextCellValue(inv.shopAddr3), fontSize: 10, hAlign: HorizontalAlign.Center, left: true, right: true);
    r++;
    setBox(r, 0, r, 3, TextCellValue('GSTIN : ${inv.shopGstin}'), bold: true, fontSize: 11, hAlign: HorizontalAlign.Left, bottom: true, left: true);
    setBox(r, 4, r, 8, TextCellValue('PH.NO:${inv.shopPhone}'), bold: true, fontSize: 11, hAlign: HorizontalAlign.Right, bottom: true, right: true);
    r++;

    setBox(r, 0, r, 3, TextCellValue('Reverse Charges (Y/N) : ${inv.reverseCharges}'), top: true, left: true, right: true);
    setBox(r, 4, r, 8, TextCellValue('Invoice No : ${inv.invoiceNo}'), bold: true, top: true, left: true, right: true);
    r++;
    setBox(r, 0, r, 3, TextCellValue('State : ${inv.sellerState}   Code : ${inv.sellerStateCode}'), bold: true, bottom: true, left: true, right: true);
    setBox(r, 4, r, 8, TextCellValue('Invoice Date : ${inv.invoiceDate}'), bold: true, bottom: true, left: true, right: true);
    r++;

    setBox(r, 0, r, 3, TextCellValue('Bill to Party'), bold: true, hAlign: HorizontalAlign.Center, allBorders: true);
    setBox(r, 4, r, 8, TextCellValue('Delivery to Party'), bold: true, hAlign: HorizontalAlign.Center, allBorders: true);
    r++;

    setBox(r, 0, r, 3, TextCellValue('Name : ${inv.billTo.name}'), bold: true, top: true, left: true, right: true);
    setBox(r, 4, r, 8, TextCellValue('Name : ${inv.deliveryTo.name}'), bold: true, top: true, left: true, right: true);
    r++;
    setBox(r, 0, r, 3, TextCellValue('Address : ${inv.billTo.addressLine1}'), bold: true, left: true, right: true);
    setBox(r, 4, r, 8, TextCellValue('Address : ${inv.deliveryTo.addressLine1}'), bold: true, left: true, right: true);
    r++;
    setBox(r, 0, r, 3, TextCellValue('          ${inv.billTo.city}'), bold: true, left: true, right: true);
    setBox(r, 4, r, 8, TextCellValue('          ${inv.deliveryTo.city}'), bold: true, left: true, right: true);
    r++;
    setBox(r, 0, r, 3, TextCellValue('State : ${inv.billTo.state}   Code : ${inv.billTo.stateCode}'), bold: true, bottom: true, left: true, right: true);
    setBox(r, 4, r, 8, TextCellValue('State : ${inv.deliveryTo.state}   Code : ${inv.deliveryTo.stateCode}'), bold: true, bottom: true, left: true, right: true);
    r++;

    final headers = ['Sl. No.', 'Product Description', 'HSN / SAC', 'Qty', 'GST', 'Rate', 'Gross Amount', 'Tax Amount', 'Total Value'];
    for (int c = 0; c < headers.length; c++) {
      setBox(r, c, r, c, TextCellValue(headers[c]), bold: true, hAlign: HorizontalAlign.Center, allBorders: true, wrap: TextWrapping.WrapText);
    }
    r++;

    for (int i = 0; i < inv.items.length; i++) {
      final it = inv.items[i];
      setBox(r, 0, r, 0, IntCellValue(i + 1), hAlign: HorizontalAlign.Center, left: true, right: true, bottom: true);
      setBox(r, 1, r, 1, TextCellValue(it.productDescription), hAlign: HorizontalAlign.Left, left: true, right: true, bottom: true, wrap: TextWrapping.WrapText);
      setBox(r, 2, r, 2, TextCellValue(it.hsnSac), hAlign: HorizontalAlign.Center, left: true, right: true, bottom: true);
      setBox(r, 3, r, 3, IntCellValue(it.qty), hAlign: HorizontalAlign.Center, left: true, right: true, bottom: true);
      setBox(r, 4, r, 4, TextCellValue('${it.gstPercent.toInt()}%'), hAlign: HorizontalAlign.Center, left: true, right: true, bottom: true);
      setBox(r, 5, r, 5, DoubleCellValue(double.parse(it.rate.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, left: true, right: true, bottom: true);
      setBox(r, 6, r, 6, DoubleCellValue(double.parse(it.grossAmount.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, left: true, right: true, bottom: true);
      setBox(r, 7, r, 7, DoubleCellValue(double.parse(it.taxAmount.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, left: true, right: true, bottom: true);
      setBox(r, 8, r, 8, DoubleCellValue(double.parse(it.totalValue.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, left: true, right: true, bottom: true);
      r++;
    }

    setBox(r, 0, r, 0, TextCellValue(''), allBorders: true);
    setBox(r, 1, r, 1, TextCellValue('Total'), bold: true, hAlign: HorizontalAlign.Center, allBorders: true);
    setBox(r, 2, r, 2, TextCellValue(''), allBorders: true);
    setBox(r, 3, r, 3, IntCellValue(inv.totalQty), bold: true, hAlign: HorizontalAlign.Center, allBorders: true);
    setBox(r, 4, r, 4, TextCellValue(''), allBorders: true);
    setBox(r, 5, r, 5, TextCellValue(''), allBorders: true);
    setBox(r, 6, r, 6, TextCellValue(''), allBorders: true);
    setBox(r, 7, r, 7, TextCellValue(''), allBorders: true);
    setBox(r, 8, r, 8, DoubleCellValue(double.parse(inv.totalInvoiceValue.toStringAsFixed(2))), bold: true, hAlign: HorizontalAlign.Right, allBorders: true);
    r++;

    setBox(r, 0, r, 0, TextCellValue(''), allBorders: true);
    setBox(r, 1, r, 1, TextCellValue('CGST 2.5%'), hAlign: HorizontalAlign.Center, allBorders: true);
    setBox(r, 2, r, 2, DoubleCellValue(double.parse(inv.cgst2_5.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, allBorders: true);
    setBox(r, 3, r, 3, TextCellValue('CGST 6%'), hAlign: HorizontalAlign.Center, allBorders: true);
    setBox(r, 4, r, 4, DoubleCellValue(double.parse(inv.cgst6.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, allBorders: true);
    setBox(r, 5, r, 5, TextCellValue('CGST 9%'), hAlign: HorizontalAlign.Center, allBorders: true);
    setBox(r, 6, r, 8, DoubleCellValue(double.parse(inv.cgst9.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, allBorders: true);
    r++;

    setBox(r, 0, r, 0, TextCellValue(''), allBorders: true);
    setBox(r, 1, r, 1, TextCellValue('SGST 2.5%'), hAlign: HorizontalAlign.Center, allBorders: true);
    setBox(r, 2, r, 2, DoubleCellValue(double.parse(inv.sgst2_5.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, allBorders: true);
    setBox(r, 3, r, 3, TextCellValue('SGST 6%'), hAlign: HorizontalAlign.Center, allBorders: true);
    setBox(r, 4, r, 4, DoubleCellValue(double.parse(inv.sgst6.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, allBorders: true);
    setBox(r, 5, r, 5, TextCellValue('SGST 9%'), hAlign: HorizontalAlign.Center, allBorders: true);
    setBox(r, 6, r, 8, DoubleCellValue(double.parse(inv.sgst9.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, allBorders: true);
    r++;

    setBox(r, 0, r, 3, TextCellValue('Total Invoice Amount in Words :'), hAlign: HorizontalAlign.Center, top: true, left: true, right: true);
    setBox(r, 4, r, 6, TextCellValue('Total Tax Amount'), allBorders: true);
    setBox(r, 7, r, 8, DoubleCellValue(double.parse(inv.totalTaxAmount.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, allBorders: true);
    r++;

    setBox(r, 0, r, 3, TextCellValue(inv.amountInWords), bold: true, hAlign: HorizontalAlign.Center, bottom: true, left: true, right: true, wrap: TextWrapping.WrapText);
    setBox(r, 4, r, 6, TextCellValue('Total Gross Amount'), allBorders: true);
    setBox(r, 7, r, 8, DoubleCellValue(double.parse(inv.totalGrossAmount.toStringAsFixed(2))), hAlign: HorizontalAlign.Right, allBorders: true);
    r++;

    setBox(r, 0, r, 3, TextCellValue('Account Number - 7891041521'), bold: true, top: true, left: true, right: true);
    setBox(r, 4, r, 6, TextCellValue('Total Invoice Value'), bold: true, allBorders: true);
    setBox(r, 7, r, 8, DoubleCellValue(double.parse(inv.totalInvoiceValue.toStringAsFixed(2))), bold: true, hAlign: HorizontalAlign.Right, allBorders: true);
    r++;

    setBox(r, 0, r, 3, TextCellValue('Account Name - SRI ANGALAMMAN TRADERS'), bold: true, left: true, right: true);
    setBox(r, 4, r, 6, TextCellValue('Roundoff Value'), bold: true, allBorders: true);
    setBox(r, 7, r, 8, IntCellValue(inv.roundoffValue), bold: true, hAlign: HorizontalAlign.Right, allBorders: true);
    r++;

    setBox(r, 0, r, 3, TextCellValue('Bank IFSC - IDIB000T041'), bold: true, left: true, right: true);
    setBox(r, 4, r, 8, TextCellValue('For ${inv.shopName}'), bold: true, hAlign: HorizontalAlign.Center, top: true, left: true, right: true);
    r++;

    setBox(r, 0, r, 3, TextCellValue('Branch Name - TIRUPPUR'), bold: true, bottom: true, left: true, right: true);
    setBox(r, 4, r, 8, TextCellValue('Authorised Signatory'), bold: true, hAlign: HorizontalAlign.Center, bottom: true, left: true, right: true);

    final encoded = excel.encode() ?? [];
    return _saveToLocation(
      name: 'Invoice_${inv.invoiceNo}',
      ext: 'xlsx',
      bytes: Uint8List.fromList(encoded),
      mimeType: MimeType.microsoftExcel,
      customDirectory: targetDirectory,
    );
  }

  static String _xmlEsc(String s) {
    return s
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static String _wP(String text, {bool bold = false, String align = 'left', int szHalfPt = 20}) {
    final lines = text.split('\n');
    final runs = StringBuffer();
    for (int i = 0; i < lines.length; i++) {
      runs.write('<w:r><w:rPr>');
      if (bold) runs.write('<w:b/>');
      runs.write('<w:sz w:val="$szHalfPt"/><w:szCs w:val="$szHalfPt"/>');
      runs.write('</w:rPr>');
      if (i > 0) runs.write('<w:br/>');
      runs.write('<w:t xml:space="preserve">${_xmlEsc(lines[i])}</w:t></w:r>');
    }
    return '<w:p><w:pPr><w:spacing w:before="20" w:after="20"/><w:jc w:val="$align"/></w:pPr>${runs.toString()}</w:p>';
  }

  static String _wTc(String text, {int gridSpan = 1, bool bold = false, String align = 'left', int szHalfPt = 19}) {
    return '<w:tc><w:tcPr>${gridSpan > 1 ? '<w:gridSpan w:val="$gridSpan"/>' : ''}</w:tcPr>${_wP(text, bold: bold, align: align, szHalfPt: szHalfPt)}</w:tc>';
  }

  static Future<String> exportWordDoc(InvoiceData inv, {String? targetDirectory}) async {
    final trs = StringBuffer();

    trs.write('<w:tr><w:tc><w:tcPr><w:gridSpan w:val="9"/></w:tcPr>'
        '${_wP(inv.shopName, bold: true, align: 'center', szHalfPt: 28)}'
        '${_wP(inv.shopAddr1, align: 'center', szHalfPt: 18)}'
        '${_wP(inv.shopAddr2, align: 'center', szHalfPt: 18)}'
        '${_wP(inv.shopAddr3, align: 'center', szHalfPt: 18)}'
        '${_wP('GSTIN : ${inv.shopGstin}          PH.NO:${inv.shopPhone}', bold: true, align: 'center', szHalfPt: 20)}'
        '</w:tc></w:tr>');

    trs.write('<w:tr>'
        '${_wTc('Reverse Charges (Y/N) : ${inv.reverseCharges}\nState : ${inv.sellerState}   Code : ${inv.sellerStateCode}', gridSpan: 4, bold: true)}'
        '${_wTc('Invoice No : ${inv.invoiceNo}\nInvoice Date : ${inv.invoiceDate}', gridSpan: 5, bold: true)}'
        '</w:tr>');

    trs.write('<w:tr>'
        '${_wTc('Bill to Party', gridSpan: 4, bold: true, align: 'center')}'
        '${_wTc('Delivery to Party', gridSpan: 5, bold: true, align: 'center')}'
        '</w:tr>');

    trs.write('<w:tr>'
        '${_wTc('Name : ${inv.billTo.name}\nAddress : ${inv.billTo.addressLine1}\n${inv.billTo.city}\nState : ${inv.billTo.state}   Code : ${inv.billTo.stateCode}', gridSpan: 4, bold: true)}'
        '${_wTc('Name : ${inv.deliveryTo.name}\nAddress : ${inv.deliveryTo.addressLine1}\n${inv.deliveryTo.city}\nState : ${inv.deliveryTo.state}   Code : ${inv.deliveryTo.stateCode}', gridSpan: 5, bold: true)}'
        '</w:tr>');

    trs.write('<w:tr>'
        '${_wTc('Sl. No.', bold: true, align: 'center')}'
        '${_wTc('Product Description', bold: true, align: 'center')}'
        '${_wTc('HSN / SAC', bold: true, align: 'center')}'
        '${_wTc('Qty', bold: true, align: 'center')}'
        '${_wTc('GST', bold: true, align: 'center')}'
        '${_wTc('Rate', bold: true, align: 'center')}'
        '${_wTc('Gross Amount', bold: true, align: 'center')}'
        '${_wTc('Tax Amount', bold: true, align: 'center')}'
        '${_wTc('Total Value', bold: true, align: 'center')}'
        '</w:tr>');

    for (int i = 0; i < inv.items.length; i++) {
      final it = inv.items[i];
      trs.write('<w:tr>'
          '${_wTc('${i + 1}', align: 'center')}'
          '${_wTc(it.productDescription)}'
          '${_wTc(it.hsnSac, align: 'center')}'
          '${_wTc('${it.qty}', align: 'center')}'
          '${_wTc('${it.gstPercent.toInt()}%', align: 'center')}'
          '${_wTc(it.rate.toStringAsFixed(2), align: 'right')}'
          '${_wTc(it.grossAmount.toStringAsFixed(2), align: 'right')}'
          '${_wTc(it.taxAmount.toStringAsFixed(2), align: 'right')}'
          '${_wTc(it.totalValue.toStringAsFixed(2), align: 'right')}'
          '</w:tr>');
    }

    trs.write('<w:tr>'
        '${_wTc('')}'
        '${_wTc('Total', bold: true, align: 'center')}'
        '${_wTc('')}'
        '${_wTc('${inv.totalQty}', bold: true, align: 'center')}'
        '${_wTc('')}'
        '${_wTc('')}'
        '${_wTc('')}'
        '${_wTc('')}'
        '${_wTc(inv.totalInvoiceValue.toStringAsFixed(2), bold: true, align: 'right')}'
        '</w:tr>');

    trs.write('<w:tr>'
        '${_wTc('')}'
        '${_wTc('CGST 2.5%', align: 'center')}'
        '${_wTc(inv.cgst2_5.toStringAsFixed(2), align: 'right')}'
        '${_wTc('CGST 6%', align: 'center')}'
        '${_wTc(inv.cgst6.toStringAsFixed(2), align: 'right')}'
        '${_wTc('CGST 9%', align: 'center')}'
        '${_wTc(inv.cgst9.toStringAsFixed(2), gridSpan: 3, align: 'right')}'
        '</w:tr>');

    trs.write('<w:tr>'
        '${_wTc('')}'
        '${_wTc('SGST 2.5%', align: 'center')}'
        '${_wTc(inv.sgst2_5.toStringAsFixed(2), align: 'right')}'
        '${_wTc('SGST 6%', align: 'center')}'
        '${_wTc(inv.sgst6.toStringAsFixed(2), align: 'right')}'
        '${_wTc('SGST 9%', align: 'center')}'
        '${_wTc(inv.sgst9.toStringAsFixed(2), gridSpan: 3, align: 'right')}'
        '</w:tr>');

    trs.write('<w:tr>'
        '${_wTc('Total Invoice Amount in Words :\n${inv.amountInWords}\n----------------------------------------\nAccount Number - 7891041521\nAccount Name - SRI ANGALAMMAN TRADERS\nBank IFSC - IDIB000T041\nBranch Name - TIRUPPUR', gridSpan: 5, bold: true)}'
        '${_wTc('Total Tax Amount : ${inv.totalTaxAmount.toStringAsFixed(2)}\nTotal Gross Amount : ${inv.totalGrossAmount.toStringAsFixed(2)}\nTotal Invoice Value : ${inv.totalInvoiceValue.toStringAsFixed(2)}\nRoundoff Value : ${inv.roundoffValue}\n\nFor ${inv.shopName}\n\nAuthorised Signatory', gridSpan: 4, bold: true, align: 'right')}'
        '</w:tr>');

    const contentTypesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>''';

    const relsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>''';

    final documentXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    <w:tbl>
      <w:tblPr>
        <w:tblW w:w="5000" w:type="pct"/>
        <w:tblBorders>
          <w:top w:val="single" w:sz="8" w:space="0" w:color="000000"/>
          <w:left w:val="single" w:sz="8" w:space="0" w:color="000000"/>
          <w:bottom w:val="single" w:sz="8" w:space="0" w:color="000000"/>
          <w:right w:val="single" w:sz="8" w:space="0" w:color="000000"/>
          <w:insideH w:val="single" w:sz="6" w:space="0" w:color="000000"/>
          <w:insideV w:val="single" w:sz="6" w:space="0" w:color="000000"/>
        </w:tblBorders>
      </w:tblPr>
      ${trs.toString()}
    </w:tbl>
    <w:sectPr>
      <w:pgSz w:w="11906" w:h="16838"/>
      <w:pgMar w:top="720" w:right="720" w:bottom="720" w:left="720"/>
    </w:sectPr>
  </w:body>
</w:document>''';

    final archive = Archive();
    final ctBytes = utf8.encode(contentTypesXml);
    final relsBytes = utf8.encode(relsXml);
    final docBytes = utf8.encode(documentXml);

    archive.addFile(ArchiveFile('[Content_Types].xml', ctBytes.length, ctBytes));
    archive.addFile(ArchiveFile('_rels/.rels', relsBytes.length, relsBytes));
    archive.addFile(ArchiveFile('word/document.xml', docBytes.length, docBytes));

    final zipBytes = ZipEncoder().encode(archive) ?? [];

    return _saveToLocation(
      name: 'Invoice_${inv.invoiceNo}',
      ext: 'docx',
      bytes: Uint8List.fromList(zipBytes),
      mimeType: MimeType.microsoftWord,
      customDirectory: targetDirectory,
    );
  }
}