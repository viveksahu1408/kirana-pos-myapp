import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/sale_model.dart';
import '../services/printer_service.dart';

class ReceiptPreviewDialog extends StatefulWidget {
  final String shopName;
  final String shopAddress;
  final String shopPhone;
  final int billNo;
  final Sale sale;
  final List<SaleItem> items;

  const ReceiptPreviewDialog({
    super.key,
    this.shopName = 'PT',
    this.shopAddress = '',
    this.shopPhone = '',
    required this.billNo,
    required this.sale,
    required this.items,
  });

  @override
  State<ReceiptPreviewDialog> createState() => _ReceiptPreviewDialogState();
}

class _ReceiptPreviewDialogState extends State<ReceiptPreviewDialog> {
  final GlobalKey _receiptKey = GlobalKey();
  int _printCount = 0;
  bool _isSaving = false;

  String _formatItemQty(SaleItem item) {
    if (!item.isLoose) return item.qtySold.toStringAsFixed(0);
    if (item.qtySold < 1) return '${(item.qtySold * 1000).round()}g';
    return '${item.qtySold.toStringAsFixed(3).replaceAll(RegExp(r'\.?0+$'), '')}kg';
  }

  Future<Uint8List?> _captureReceiptPng() async {
    try {
      RenderRepaintBoundary? boundary =
          _receiptKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;

      ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      return null;
    }
  }

  Future<void> _saveToGallery() async {
    setState(() => _isSaving = true);
    try {
      final bytes = await _captureReceiptPng();
      if (bytes == null) throw Exception('Receipt image capture nahi ho payi!');

      final now = DateTime.now();
      final timeStr =
          '${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}-${now.second.toString().padLeft(2, '0')}';
      final cleanCust = widget.sale.customerName
          .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
      final fileName = 'Bill_${widget.billNo}_${cleanCust}_$timeStr.png';

      String? savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Bill Image Save Karein',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['png'],
        bytes: bytes,
      );

      if (savedPath != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bill Image Downloads/Gallery me save ho gayi!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _shareReceiptImage() async {
    final bytes = await _captureReceiptPng();
    if (bytes == null) return;

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/Bill_${widget.billNo}.png');
    await file.writeAsBytes(bytes);

    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'Bill #${widget.billNo} - Rs ${widget.sale.totalAmount.toStringAsFixed(2)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Colors.indigo,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Bill #${widget.billNo} Preview',
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),

          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(8),
              child: RepaintBoundary(
                key: _receiptKey,
                child: Container(
                  width: PrinterService.isTwoInch ? 290 : 340,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: DefaultTextStyle(
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 11,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Date & Time sabse upar
                        Text(
                          'Date: ${widget.sale.dateTime}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 2),
                        // 2. Uske neeche Shop Name (sirf yahi bold)
                        Text(
                          widget.shopName.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        if (widget.shopAddress.isNotEmpty)
                          Text(widget.shopAddress, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10)),
                        if (widget.shopPhone.isNotEmpty)
                          Text('Ph: ${widget.shopPhone}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 10)),
                        const Divider(color: Colors.black, thickness: 1, height: 10),
                        // 3. Uske neeche Bill No, Payment Mode aur Customer Name
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Bill: #${widget.billNo}', style: const TextStyle(fontSize: 14)),
                            Text(widget.sale.paymentMode, style: const TextStyle(fontSize: 14)),
                          ],
                        ),
                        Text('Cust: ${widget.sale.customerName}', style: const TextStyle(fontSize: 14)),
                        const Divider(color: Colors.black, thickness: 1, height: 10),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('# Item (Qty x Rate)', style: TextStyle(fontSize: 14)),
                            Text('Total', style: TextStyle(fontSize: 14)),
                          ],
                        ),
                        const Divider(color: Colors.black, thickness: 1, height: 10),
                        ...List.generate(widget.items.length, (i) {
                          final item = widget.items[i];
                          double itemTotal = item.qtySold * item.sellPrice;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${i + 1}. ${item.productName}',
                                  style: const TextStyle(
                                    fontSize: 17,
                                    color: Colors.black,
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '   ${_formatItemQty(item)} x ${item.sellPrice.toStringAsFixed(0)}',
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                    Text(
                                      'Rs ${itemTotal.toStringAsFixed(2)}',
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }),
                        const Divider(color: Colors.black, thickness: 1, height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Items: ${widget.items.length}', style: const TextStyle(fontSize: 12)),
                            const Text('TOTAL:', style: TextStyle(fontSize: 14)),
                            Text(
                              'Rs ${widget.sale.totalAmount.toStringAsFixed(2)}',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ],
                        ),
                        const Divider(color: Colors.black, thickness: 1, height: 10),
                        const Text(
                          'Thank You! Visit Again',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          if (_printCount > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'Printed Copies: $_printCount',
                style: const TextStyle(color: Colors.green, fontSize: 12),
              ),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.download, size: 18),
                        label: Text(_isSaving ? 'Saving...' : 'Save Image'),
                        onPressed: _isSaving ? null : _saveToGallery,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.share, size: 18, color: Colors.green),
                        label: const Text('WhatsApp'),
                        onPressed: _shareReceiptImage,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.print),
                    label: Text(_printCount == 0 ? 'Print Thermal Receipt' : 'Print Again'),
                    onPressed: () async {
                      try {
                        await PrinterService.printReceipt(
                          shopName: widget.shopName,
                          shopAddress: widget.shopAddress,
                          shopPhone: widget.shopPhone,
                          billNo: widget.billNo,
                          sale: widget.sale,
                          items: widget.items,
                        );
                        setState(() => _printCount++);
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Pehle upar print icon se Bluetooth printer connect karein!'),
                            ),
                          );
                        }
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}