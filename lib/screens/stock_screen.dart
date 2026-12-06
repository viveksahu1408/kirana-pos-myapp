import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../models/product_model.dart';
import '../services/backup_service.dart';
import '../widgets/pin_dialogs.dart';
import 'barcode_scanner_screen.dart';

class StockScreen extends StatefulWidget {
  const StockScreen({super.key});

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  List<Product> _products = [];
  List<Product> _filtered = [];
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    final data = await DBHelper.instance.getAllProducts();
    setState(() {
      _products = data;
      _filterProducts(_searchCtrl.text);
    });
  }

  void _filterProducts(String query) {
    if (query.isEmpty) {
      setState(() => _filtered = _products);
      return;
    }
    setState(() {
      _filtered = _products
          .where((p) =>
              p.name.toLowerCase().contains(query.toLowerCase()) ||
              p.barcode.contains(query))
          .toList();
    });
  }

  String _formatStock(Product p) {
    if (!p.isLoose) return '${p.stockQty.toInt()} pcs';
    return '${p.stockQty.toStringAsFixed(3).replaceAll(RegExp(r'\.?0+$'), '')} kg';
  }

  // Point 7: Stock screen par direct Barcode Scan (Existing mile toh refill, naya mile toh add)
  Future<void> _scanBarcodeForStock() async {
    final code = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (code == null) return;

    final matched = _products.where((p) => p.barcode == code).toList();
    if (matched.isNotEmpty) {
      _showAddEditDialog(product: matched.first);
    } else {
      _showAddEditDialog(prefillBarcode: code);
    }
  }

  void _showAddEditDialog({Product? product, String prefillBarcode = ''}) {
    final nameCtrl = TextEditingController(text: product?.name ?? '');
    final barcodeCtrl = TextEditingController(text: product?.barcode ?? prefillBarcode);
    final buyCtrl = TextEditingController(text: product?.buyPrice.toString() ?? '');
    final sellCtrl = TextEditingController(text: product?.sellPrice.toString() ?? '');
    final stockCtrl = TextEditingController(
      text: product != null
          ? (product.isLoose ? product.stockQty.toString() : product.stockQty.toInt().toString())
          : '',
    );
    final addMoreStockCtrl = TextEditingController();
    bool isLoose = product?.isLoose ?? false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(product == null ? 'Naya Product Jodein' : 'Stock Refill / Edit'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Product Name *'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: barcodeCtrl,
                        decoration: const InputDecoration(labelText: 'Barcode (Optional)'),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.qr_code_scanner, color: Colors.indigo),
                      onPressed: () async {
                        final code = await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
                        );
                        if (code != null) {
                          setDialogState(() => barcodeCtrl.text = code);
                        }
                      },
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Loose / Weight Item (Kg/Gram)?'),
                  subtitle: Text(isLoose ? 'Rate & Stock in Kg' : 'Rate & Stock in Pieces'),
                  value: isLoose,
                  onChanged: (val) => setDialogState(() => isLoose = val),
                ),
                TextField(
                  controller: buyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: isLoose ? 'Buy Price (per Kg ₹) *' : 'Buy Price (per Pc ₹) *',
                  ),
                ),
                TextField(
                  controller: sellCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: isLoose ? 'Sell Price (per Kg ₹) *' : 'Sell Price (per Pc ₹) *',
                  ),
                ),
                if (product != null) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: addMoreStockCtrl,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: isLoose
                          ? '+ Naya Stock Jodein (Kg me, Current: ${_formatStock(product)})'
                          : '+ Naya Stock Jodein (Pcs me, Current: ${_formatStock(product)})',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: stockCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: product == null
                        ? (isLoose ? 'Opening Stock (Kg) *' : 'Opening Stock (Pcs) *')
                        : (isLoose ? 'Total Stock Override (Kg)' : 'Total Stock Override (Pcs)'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    buyCtrl.text.isEmpty ||
                    sellCtrl.text.isEmpty) {
                  return;
                }

                double baseStock = double.tryParse(stockCtrl.text) ?? 0;
                double extraAdded = double.tryParse(addMoreStockCtrl.text) ?? 0;
                double finalStock = baseStock + extraAdded;

                final item = Product(
                  id: product?.id,
                  name: nameCtrl.text.trim(),
                  barcode: barcodeCtrl.text.trim(),
                  buyPrice: double.tryParse(buyCtrl.text) ?? 0,
                  sellPrice: double.tryParse(sellCtrl.text) ?? 0,
                  stockQty: finalStock,
                  isLoose: isLoose,
                );

                if (product == null) {
                  await DBHelper.instance.insertProduct(item);
                } else {
                  await DBHelper.instance.updateProduct(item);
                }
                if (ctx.mounted) Navigator.pop(ctx);
                _loadProducts();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showBackupMenu() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Offline Data Backup & Restore'),
        content: const Text(
          'Apne saare products aur sales ka backup Downloads folder me save karein, ya purane backup se data wapas layein.',
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.upload_file, color: Colors.orange),
            label: const Text('Restore Data'),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                bool ok = await BackupService.restoreBackup();
                if (ok && mounted) {
                  _loadProducts();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Data restore ho gaya!')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString())),
                  );
                }
              }
            },
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.indigo,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.backup),
            label: const Text('Create Backup'),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                String? savedPath = await BackupService.createBackup();
                if (savedPath != null && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Backup file Downloads/Files me save ho gayi!')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString())),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stock / Inventory'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.backup),
            tooltip: 'Backup & Restore',
            onPressed: _showBackupMenu,
          ),
          IconButton(
            icon: const Icon(Icons.vpn_key),
            tooltip: 'Change Owner PIN',
            onPressed: () => PinDialogs.showChangePinDialog(context),
          ),
        ],
      ),
      body: Column(
        children: [
          // Point 7: Search Bar + Direct Scan Button
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _filterProducts,
                    decoration: InputDecoration(
                      hintText: 'Product naam ya barcode search karein...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 14),
                  ),
                  onPressed: _scanBarcodeForStock,
                  child: const Icon(Icons.qr_code_scanner),
                ),
              ],
            ),
          ),
          Expanded(
            child: _filtered.isEmpty
                ? const Center(child: Text('Koi product nahi mila. Neeche + button se jodein!'))
                : ListView.builder(
                    itemCount: _filtered.length,
                    itemBuilder: (_, i) {
                      final p = _filtered[i];
                      final isLow = p.stockQty <= 5;
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        child: ListTile(
                          title: Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Buy: ₹${p.buyPrice} | Sell: ₹${p.sellPrice}${p.isLoose ? "/kg" : ""} | Barcode: ${p.barcode.isEmpty ? "N/A" : p.barcode}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isLow ? Colors.red.shade100 : Colors.green.shade100,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  _formatStock(p),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isLow ? Colors.red.shade900 : Colors.green.shade900,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit, color: Colors.indigo),
                                onPressed: () => _showAddEditDialog(product: p),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () async {
                                  await DBHelper.instance.deleteProduct(p.id!);
                                  _loadProducts();
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        onPressed: () => _showAddEditDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Item'),
      ),
    );
  }
}