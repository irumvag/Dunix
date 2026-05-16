import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../models/purchase_model.dart';
import '../../models/restaurant_model.dart';

/// Generates an owner-facing transactions / sales report as a PDF.
///
/// The report includes:
///   - Restaurant header (name, address, payment numbers if any)
///   - Date-range + status filter applied
///   - A summary card (total revenue, redeemed count, pending count)
///   - One table row per transaction (date, customer-id-suffix, package,
///     amount, status). Customer IDs are truncated; codes are NEVER printed.
///   - Footer with generation timestamp
class PdfReportService {
  /// Build the PDF bytes. Pass an already-filtered list of purchases.
  static Future<Uint8List> buildTransactionsReport({
    required RestaurantModel restaurant,
    required List<PurchaseModel> purchases,
    String? statusLabel, // "All", "Active", "Redeemed", etc.
  }) async {
    final doc = pw.Document();
    final money = NumberFormat('#,##0', 'en_US');
    final dateFmt = DateFormat('d MMM yyyy');
    final dateTimeFmt = DateFormat('d MMM yyyy HH:mm');
    final now = DateTime.now();

    // ── Aggregates ───────────────────────────────────────────────────────────
    final totalRevenue = purchases
        .where((p) =>
            p.status == PurchaseStatus.active ||
            p.status == PurchaseStatus.redeemed)
        .fold<double>(0, (sum, p) => sum + p.amountPaid);
    final redeemedCount =
        purchases.where((p) => p.status == PurchaseStatus.redeemed).length;
    final pendingCount = purchases
        .where((p) => p.status == PurchaseStatus.pendingPayment)
        .length;
    final activeCount =
        purchases.where((p) => p.status == PurchaseStatus.active).length;

    final brand = PdfColor.fromInt(0xFFB71C1C);   // primary crimson
    final muted = PdfColor.fromInt(0xFF9E9E9E);
    final success = PdfColor.fromInt(0xFF2E7D32);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 12),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(width: 0.5, color: PdfColors.grey400),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    restaurant.name,
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: brand,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    '${restaurant.cuisine} · ${restaurant.address}',
                    style: pw.TextStyle(fontSize: 10, color: muted),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'DineIX',
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: brand,
                    ),
                  ),
                  pw.Text(
                    'Sales Report',
                    style: pw.TextStyle(fontSize: 10, color: muted),
                  ),
                ],
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Generated ${dateTimeFmt.format(now)}   ·   '
            'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: pw.TextStyle(fontSize: 8, color: muted),
          ),
        ),
        build: (ctx) => [
          pw.SizedBox(height: 16),

          // ── Summary card ─────────────────────────────────────────────────
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFFAF5F5),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _summaryItem(
                    'Total Revenue', 'RWF ${money.format(totalRevenue)}',
                    color: brand, big: true),
                _summaryItem('Redeemed', '$redeemedCount', color: success),
                _summaryItem('Active', '$activeCount'),
                _summaryItem('Pending', '$pendingCount'),
                _summaryItem('Total', '${purchases.length}'),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          if (statusLabel != null) ...[
            pw.Text(
              'Filter: $statusLabel',
              style: pw.TextStyle(
                  fontSize: 10,
                  color: muted,
                  fontStyle: pw.FontStyle.italic),
            ),
            pw.SizedBox(height: 8),
          ],

          // ── Transactions table ──────────────────────────────────────────
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: pw.BoxDecoration(color: brand),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.center,
            },
            columnWidths: const {
              0: pw.FlexColumnWidth(2),
              1: pw.FlexColumnWidth(2),
              2: pw.FlexColumnWidth(3),
              3: pw.FlexColumnWidth(1.2),
              4: pw.FlexColumnWidth(2),
              5: pw.FlexColumnWidth(1.5),
            },
            headers: ['Date', 'Customer ID', 'Package', 'Meals', 'Amount',
                'Status'],
            data: purchases.map((p) {
              return [
                dateFmt.format(p.purchasedAt),
                _shortId(p.userId),
                p.packageTitle,
                '${p.usedCodes.length}/${p.quantity}',
                'RWF ${money.format(p.amountPaid)}',
                _statusLabel(p.status),
              ];
            }).toList(),
          ),

          if (purchases.isEmpty) ...[
            pw.SizedBox(height: 24),
            pw.Center(
              child: pw.Text(
                'No transactions for the selected filter.',
                style: pw.TextStyle(color: muted, fontSize: 11),
              ),
            ),
          ],

          pw.SizedBox(height: 24),

          // Notes
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Notes',
                  style: pw.TextStyle(
                      fontSize: 10, fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 4),
                pw.Bullet(
                  text: 'Revenue counts only Active and Redeemed purchases.',
                  style: pw.TextStyle(fontSize: 9, color: muted),
                ),
                pw.Bullet(
                  text:
                      'Customer IDs are shown as the last 6 characters of their user ID for privacy.',
                  style: pw.TextStyle(fontSize: 9, color: muted),
                ),
                pw.Bullet(
                  text:
                      'Redemption codes are confidential and never appear in this report.',
                  style: pw.TextStyle(fontSize: 9, color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  /// Show the system print / share / save sheet with the generated bytes.
  /// Returns false if the user dismissed the sheet without saving/printing.
  static Future<bool> shareReport({
    required Uint8List bytes,
    required String filename,
  }) async {
    return Printing.sharePdf(bytes: bytes, filename: filename);
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static pw.Widget _summaryItem(String label, String value,
      {PdfColor? color, bool big = false}) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 9,
            color: PdfColor.fromInt(0xFF9E9E9E),
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: big ? 14 : 12,
            fontWeight: pw.FontWeight.bold,
            color: color ?? PdfColors.black,
          ),
        ),
      ],
    );
  }

  static String _shortId(String id) {
    if (id.length <= 6) return id;
    return id.substring(id.length - 6);
  }

  static String _statusLabel(PurchaseStatus s) {
    switch (s) {
      case PurchaseStatus.active:
        return 'PAID';
      case PurchaseStatus.redeemed:
        return 'REDEEMED';
      case PurchaseStatus.expired:
        return 'EXPIRED';
      case PurchaseStatus.pendingPayment:
        return 'PENDING';
    }
  }
}
