import 'package:flutter/material.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import '../database/db_helper.dart';
import '../models/product_model.dart';
import '../models/sale_model.dart';
import '../services/printer_service.dart';
import '../widgets/receipt_preview_dialog.dart';
import 'barcode_scanner_screen.dart';

class CartItem {
  final Product product;
  int qty;
  CartItem({required this.product, this.qty = 1});
}

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  List<Product> _products = [];
  List<Product> _searchResults = [];
  final List<CartItem> _cart = [];
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _customerCtrl = TextEditingController(text: 'Cash');
  String _paymentMode = 'Cash';
  BluetoothDevice? _selectedPrinter;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    final data = await DBHelper.instance.getAllProducts();
    setState(() => _products = data);
  }

  void _onSearch(String query) {
    if (query.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    setState(() {
      _searchResults = _products
          .where((p) =>
              p.stockQty > 0 &&
              (p.name.toLowerCase().contains(query.toLowerCase()) ||
                  p.barcode == query))
          .toList();
    });
  }

  void _addToCart(Product product) {
    if (product.stockQty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ye item Out of Stock hai!')),
      );
      return;
    }

    setState(() {
      int index = _cart.indexWhere((item) => item.product.id == product.id);
      if (index != -1) {
        if (_cart[index].qty < product.stockQty) {
          _cart[index].qty++;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Sirf ${product.stockQty} stock available hai!')),
          );
        }
      } else {
        _cart.add(CartItem(product: product, qty: 1));
      }
      _searchCtrl.clear();
      _searchResults = [];
    });
  }

  Future<void> _scanAndAdd() async {
    final code = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (code != null) {
      final matched = _products.where((p) => p.barcode == code).toList();
      if (matched.isNotEmpty) {
        _addToCart(matched.first);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Barcode "$code" ka koi product nahi mila!')),
          );
        }
      }
    }
  }

  double get _totalAmount =>
      _cart.fold(0, (sum, item) => sum + (item.product.sellPrice * item.qty));

  double get _totalProfit => _cart.fold(
      0,
      (sum, item) =>
          sum + ((item.product.sellPrice - item.product.buyPrice) * item.qty));

  Future<void> _selectPrinterDialog() async {
    List<BluetoothDevice> devices = await PrinterService.getPairedDevices();
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Printer & Paper Settings'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Paper Size Chunein:', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('2-Inch (58mm)'),
                      selected: PrinterService.isTwoInch,
                      selectedColor: Colors.indigo,
                      labelStyle: TextStyle(
                        color: PrinterService.isTwoInch ? Colors.white : Colors.black,
                      ),
                      onSelected: (_) {
                        setDialogState(() => PrinterService.isTwoInch = true);
                        setState(() {});
                      },
                    ),
                    ChoiceChip(
                      label: const Text('3-Inch (80mm)'),
                      selected: !PrinterService.isTwoInch,
                      selectedColor: Colors.indigo,
                      labelStyle: TextStyle(
                        color: !PrinterService.isTwoInch ? Colors.white : Colors.black,
                      ),
                      onSelected: (_) {
                        setDialogState(() => PrinterService.isTwoInch = false);
                        setState(() {});
                      },
                    ),
                  ],
                ),
                const Divider(height: 20),
                const Text('Paired Bluetooth Printers:', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                devices.isEmpty
                    ? const Text('Koi paired Bluetooth device nahi mila. Pehle phone ki Bluetooth settings se printer pair karein.')
                    : SizedBox(
                        width: double.maxFinite,
                        child: ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: devices.length,
                          itemBuilder: (_, i) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.print, color: Colors.indigo),
                            title: Text(devices[i].name ?? 'Unknown Printer'),
                            subtitle: Text(devices[i].address ?? ''),
                            onTap: () async {
                              bool ok = await PrinterService.connectPrinter(devices[i]);
                              if (ok) {
                                setState(() => _selectedPrinter = devices[i]);
                              }
                              if (mounted) Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(ok
                                      ? 'Printer Connected: ${devices[i].name}'
                                      : 'Printer connect nahi ho paya!'),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _checkout() async {
    if (_cart.isEmpty) return;

    final double finalBillAmount = _totalAmount;
    final double finalBillProfit = _totalProfit;

    final now = DateTime.now();
    final formattedDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final sale = Sale(
      dateTime: formattedDate,
      customerName: _customerCtrl.text.trim().isEmpty
          ? 'Cash'
          : _customerCtrl.text.trim(),
      totalAmount: finalBillAmount,
      totalProfit: finalBillProfit,
      paymentMode: _paymentMode,
    );

    final saleItems = _cart
        .map((c) => SaleItem(
              saleId: 0,
              productId: c.product.id!,
              productName: c.product.name,
              qtySold: c.qty,
              sellPrice: c.product.sellPrice,
              profit: (c.product.sellPrice - c.product.buyPrice) * c.qty,
            ))
        .toList();

    int billNo = await DBHelper.instance.createSaleWithStockUpdate(sale, saleItems);

    setState(() {
      _cart.clear();
      _customerCtrl.text = 'Cash';
    });
    _loadProducts();

    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => ReceiptPreviewDialog(
          shopName: 'PT',
         // shopAddress: 'Main Market, India',
         // shopPhone: '9876543210',
          billNo: billNo,
          sale: sale,
          items: saleItems,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quick Billing (POS)'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                PrinterService.isTwoInch ? '2"' : '3"',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.print,
              color: _selectedPrinter != null ? Colors.greenAccent : Colors.white,
            ),
            tooltip: 'Printer & Paper Settings',
            onPressed: _selectPrinterDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _onSearch,
                    decoration: InputDecoration(
                      hintText: 'Item search karein...',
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
                  onPressed: _scanAndAdd,
                  child: const Icon(Icons.qr_code_scanner),
                ),
              ],
            ),
          ),

          if (_searchResults.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 160),
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.indigo.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.indigo.shade200),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _searchResults.length,
                itemBuilder: (_, i) {
                  final p = _searchResults[i];
                  return ListTile(
                    dense: true,
                    title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('Rate: ₹${p.sellPrice} | Stock: ${p.stockQty}'),
                    trailing: const Icon(Icons.add_circle, color: Colors.indigo),
                    onTap: () => _addToCart(p),
                  );
                },
              ),
            ),

          Expanded(
            child: _cart.isEmpty
                ? const Center(child: Text('Cart khali hai. Item search ya scan karein!'))
                : ListView.builder(
                    itemCount: _cart.length,
                    itemBuilder: (_, i) {
                      final item = _cart[i];
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        child: ListTile(
                          title: Text(item.product.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('₹${item.product.sellPrice} x ${item.qty} = ₹${(item.product.sellPrice * item.qty).toStringAsFixed(2)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                                onPressed: () {
                                  setState(() {
                                    if (item.qty > 1) {
                                      item.qty--;
                                    } else {
                                      _cart.removeAt(i);
                                    }
                                  });
                                },
                              ),
                              Text('${item.qty}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline, color: Colors.green),
                                onPressed: () => _addToCart(item.product),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              border: Border(top: BorderSide(color: Colors.grey.shade300)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customerCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Customer Name',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    DropdownButton<String>(
                      value: _paymentMode,
                      items: ['Cash', 'UPI / Online', 'Card']
                          .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                          .toList(),
                      onChanged: (val) => setState(() => _paymentMode = val!),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total: ₹${_totalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                      onPressed: _cart.isEmpty ? null : _checkout,
                      icon: const Icon(Icons.check_circle),
                      label: const Text('Complete Bill', style: TextStyle(fontSize: 16)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}