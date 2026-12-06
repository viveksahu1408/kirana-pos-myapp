import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/product_model.dart';
import '../services/printer_service.dart';

class StockPreviewDialog extends StatefulWidget {
  final String shopName;
  final String filterLabel;
  final List<Product> products;

  const StockPreviewDialog({
    super.key,
    this.shopName = 'PT',
    required this.filterLabel,
    required this.products,
  });

  @override
  State<StockPreviewDialog> createState() => _StockPreviewDialogState();
}

class _StockPreviewDialogState extends State<StockPreviewDialog> {
  final GlobalKey _stockKey = GlobalKey();
  int _printCount = 0;
  bool _isSaving = false;

  Future<Uint8List?> _capturePng() async {
    try {
      RenderRepaintBoundary? boundary =
          _stockKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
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
      final bytes = await _capturePng();
      if (bytes == null) throw Exception('Stock list image capture nahi ho payi!');

      final now = DateTime.now();
      final dateTimeStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}-${now.second.toString().padLeft(2, '0')}';
      final fileName = 'Stock_List_$dateTimeStr.png';

      String? savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Stock Order List Image Save Karein',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['png'],
        bytes: bytes,
      );

      if (savedPath != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Stock Order List Image save ho gayi!')),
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

  Future<void> _shareImage() async {
    final bytes = await _capturePng();
    if (bytes == null) return;

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/Stock_Order_List.png');
    await file.writeAsBytes(bytes);

    await Share.shareXFiles(
      [XFile(file.path)],
      text: '${widget.shopName} - Stock Order List (${widget.products.length} Items)',
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Colors.deepOrange,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Stock List Preview (${widget.products.length})',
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
                key: _stockKey,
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
                        // Sirf Shop Name bold me rahega
                        Text(
                          widget.shopName.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const Text(
                          'STOCK ORDER LIST',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12),
                        ),
                        Text('Filter: ${widget.filterLabel}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 10)),
                        Text('Date: $dateStr', textAlign: TextAlign.center, style: const TextStyle(fontSize: 10)),
                        const Divider(color: Colors.black, thickness: 1, height: 10),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('# Product Name', style: TextStyle(fontSize: 11)),
                            Text('Bacha', style: TextStyle(fontSize: 11)),
                          ],
                        ),
                        const Divider(color: Colors.black, thickness: 1, height: 10),
                        ...List.generate(widget.products.length, (i) {
                          final prod = widget.products[i];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${i + 1}. ${prod.name}',
                                    style: const TextStyle(fontSize: 17),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  prod.isLoose
                                      ? '${prod.stockQty.toStringAsFixed(3).replaceAll(RegExp(r'\.?0+$'), '')} kg'
                                      : '${prod.stockQty.toInt()} pcs',
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ],
                            ),
                          );
                        }),
                        const Divider(color: Colors.black, thickness: 1, height: 10),
                        Text(
                          'Total Items: ${widget.products.length}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12),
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
                        onPressed: _shareImage,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepOrange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.print),
                    label: Text(_printCount == 0 ? 'Print Stock List' : 'Print Again'),
                    onPressed: () async {
                   try {
                     final bytes = await _capturePng();
                     if (bytes == null) {
                       throw Exception('Stock list image capture nahi ho payi!');
                     }
                     await PrinterService.printReceiptImage(bytes);
                     setState(() => _printCount++);
                   } catch (e) {
                     if (mounted) {
                       ScaffoldMessenger.of(context).showSnackBar(
                         const SnackBar(
                           content: Text('Pehle Billing screen ke print icon se Bluetooth printer connect karein!'),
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