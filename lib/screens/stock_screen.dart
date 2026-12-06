import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../models/product_model.dart';
import '../widgets/pin_dialogs.dart';
import '../services/backup_service.dart';
import 'barcode_scanner_screen.dart';

class StockScreen extends StatefulWidget {
  const StockScreen({super.key});

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  List<Product> _allProducts = [];
  List<Product> _filteredProducts = [];
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    final products = await DBHelper.instance.getAllProducts();
    setState(() {
      _allProducts = products;
      _filterProducts(_searchController.text);
    });
  }

  void _filterProducts(String query) {
    if (query.isEmpty) {
      _filteredProducts = _allProducts;
    } else {
      _filteredProducts = _allProducts
          .where((p) =>
              p.name.toLowerCase().contains(query.toLowerCase()) ||
              p.barcode.contains(query))
          .toList();
    }
    setState(() {});
  }

  // Offline Backup & Restore Dialog
  void _showBackupDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Offline Data Backup & Restore'),
        content: const Text(
          'Apne saare products aur sales ka backup WhatsApp/Drive par safe rakhein, ya purane backup se data wapas layein.',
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
                    const SnackBar(
                      content: Text('Data restore ho gaya! App ko ek baar restart karein.'),
                    ),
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
                    const SnackBar(
                      duration: Duration(seconds: 4),
                      content: Text('Backup file Downloads/Files me save ho gayi hai!'),
                    ),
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

  // Naya Product Add karne ya Edit karne ka Dialog
  void _showProductDialog({Product? product}) {
    final nameCtrl = TextEditingController(text: product?.name ?? '');
    final barcodeCtrl = TextEditingController(text: product?.barcode ?? '');
    final buyCtrl = TextEditingController(
        text: product != null ? product.buyPrice.toString() : '');
    final sellCtrl = TextEditingController(
        text: product != null ? product.sellPrice.toString() : '');
    final stockCtrl = TextEditingController(
        text: product != null ? product.stockQty.toString() : '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(product == null ? 'Naya Product Add Karein' : 'Product Edit Karein'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Product Name *'),
              ),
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
                      final scannedCode = await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const BarcodeScannerScreen()),
                      );
                      if (scannedCode != null) {
                        barcodeCtrl.text = scannedCode;
                      }
                    },
                  )
                ],
              ),
              TextField(
                controller: buyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Purchase Price (Kharid Rate) *'),
              ),
              TextField(
                controller: sellCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Selling Price (Bechne ka Rate) *'),
              ),
              TextField(
                controller: stockCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Stock Quantity *'),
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
            style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo, foregroundColor: Colors.white),
            onPressed: () async {
              if (nameCtrl.text.isEmpty ||
                  buyCtrl.text.isEmpty ||
                  sellCtrl.text.isEmpty ||
                  stockCtrl.text.isEmpty) {
                return;
              }

              final newProd = Product(
                id: product?.id,
                name: nameCtrl.text.trim(),
                barcode: barcodeCtrl.text.trim(),
                buyPrice: double.tryParse(buyCtrl.text) ?? 0,
                sellPrice: double.tryParse(sellCtrl.text) ?? 0,
                stockQty: int.tryParse(stockCtrl.text) ?? 0,
              );

              if (product == null) {
                await DBHelper.instance.insertProduct(newProd);
              } else {
                await DBHelper.instance.updateProduct(newProd);
              }

              if (mounted) Navigator.pop(ctx);
              _loadProducts();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // Purane Stock me naya maal jodne ke liye Quick Dialog
  void _quickAddStock(Product product) {
    final addCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${product.name} - Stock Badhayein'),
        content: TextField(
          controller: addCtrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Kitna naya stock aaya? (Qty)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              int added = int.tryParse(addCtrl.text) ?? 0;
              if (added > 0) {
                final updated = Product(
                  id: product.id,
                  name: product.name,
                  barcode: product.barcode,
                  buyPrice: product.buyPrice,
                  sellPrice: product.sellPrice,
                  stockQty: product.stockQty + added,
                );
                await DBHelper.instance.updateProduct(updated);
                if (mounted) Navigator.pop(ctx);
                _loadProducts();
              }
            },
            child: const Text('Add Stock'),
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
            onPressed: _showBackupDialog,
          ),
          IconButton(
            icon: const Icon(Icons.vpn_key),
            tooltip: 'Owner PIN Change Karein',
            onPressed: () => PinDialogs.showChangePinDialog(context),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: TextField(
              controller: _searchController,
              onChanged: _filterProducts,
              decoration: InputDecoration(
                hintText: 'Product ka naam ya barcode search karein...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          // Product List
          Expanded(
            child: _filteredProducts.isEmpty
                ? const Center(child: Text('Koi product nahi mila. Naya add karein!'))
                : ListView.builder(
                    itemCount: _filteredProducts.length,
                    itemBuilder: (ctx, index) {
                      final prod = _filteredProducts[index];
                      final isLowStock = prod.stockQty <= 5;
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        child: ListTile(
                          title: Text(prod.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                            'Buy: ₹${prod.buyPrice} | Sell: ₹${prod.sellPrice}\nBarcode: ${prod.barcode.isEmpty ? "N/A" : prod.barcode}',
                          ),
                          isThreeLine: true,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isLowStock ? Colors.red.shade100 : Colors.green.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Stock: ${prod.stockQty}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isLowStock ? Colors.red.shade900 : Colors.green.shade900,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle, color: Colors.green),
                                tooltip: 'Stock Badhayein',
                                onPressed: () => _quickAddStock(prod),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit, color: Colors.blue),
                                onPressed: () => _showProductDialog(product: prod),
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
        onPressed: () => _showProductDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Product'),
      ),
    );
  }
}