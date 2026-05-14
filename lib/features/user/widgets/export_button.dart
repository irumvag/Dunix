import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../models/purchase_model.dart';
import '../../../core/constants/app_colors.dart';

/// A button that exports a list of [PurchaseModel] objects to a CSV file
/// and shares it via the system share sheet.
class ExportButton extends StatefulWidget {
  final List<PurchaseModel> purchases;
  final String filename;
  final String tooltip;

  const ExportButton({
    super.key,
    required this.purchases,
    this.filename = 'purchase_history',
    this.tooltip = 'Export CSV',
  });

  @override
  State<ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends State<ExportButton> {
  bool _exporting = false;

  Future<void> _export() async {
    if (widget.purchases.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nothing to export yet.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _exporting = true);
    try {
      final csv = _buildCsv(widget.purchases);
      final dir = await getTemporaryDirectory();
      final dateTag =
          DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final file =
          File('${dir.path}/${widget.filename}_$dateTag.csv');
      await file.writeAsString(csv);

      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: 'Purchase History Export',
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export failed: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _buildCsv(List<PurchaseModel> purchases) {
    final dateFmt = DateFormat('yyyy-MM-dd HH:mm');
    final buf = StringBuffer();

    // Header
    buf.writeln(
        'Date,Package,Restaurant,Amount (RWF),Quantity,'
        'Meals Redeemed,Status,Package Type,Expires At');

    for (final p in purchases) {
      buf.writeln([
        dateFmt.format(p.purchasedAt),
        _csvCell(p.packageTitle),
        _csvCell(p.restaurantName),
        p.amountPaid.toStringAsFixed(0),
        p.quantity,
        p.isSubscription
            ? p.totalSubscriptionRedemptions
            : p.redeemedCount,
        p.status.name,
        p.packageType,
        dateFmt.format(p.expiresAt),
      ].join(','));
    }

    return buf.toString();
  }

  /// Wraps a cell value in quotes and escapes embedded quotes.
  String _csvCell(String value) =>
      '"${value.replaceAll('"', '""')}"';

  @override
  Widget build(BuildContext context) {
    return _exporting
        ? const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white),
            ),
          )
        : IconButton(
            icon: const Icon(Icons.download_outlined),
            tooltip: widget.tooltip,
            onPressed: _export,
          );
  }
}
