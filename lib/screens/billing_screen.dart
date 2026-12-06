import 'package:flutter/material.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import '../database/db_helper.dart';
import '../models/product_model.dart';
import '../models/sale_model.dart';
import '../services/printer_service.dart';
import '../services/cart_service.dart';
import '../widgets/pin_dialogs.dart';
import '../widgets/receipt_preview_dialog.dart';
import 'barcode_scanner_screen.dart';
import 'stock_screen.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  List<Product> _products = [];
  List<Product> _searchResults = [];
  List<CartItem> get _cart => CartService.items;

  final TextEditingController _searchCtrl = TextEditingController();
  late final TextEditingController _customerCtrl;
  String get _paymentMode => CartService.paymentMode;
  BluetoothDevice? _selectedPrinter;

  @override
  void initState() {
    super.initState();
    _customerCtrl = TextEditingController(text: CartService.customerName);
    _loadProducts();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _customerCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    final data = await DBHelper.instance.getAllProducts();
    if (!mounted) return;
    setState(() => _products = data);
  }

  // Point 3: 0 stock wale items bhi search me dikhenge
  void _onSearch(String query) {
    if (query.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    setState(() {
      _searchResults = _products
          .where((p) =>
              p.name.toLowerCase().contains(query.toLowerCase()) ||
              p.barcode == query)
          .toList();
    });
  }

  String _formatQty(double qty, bool isLoose) {
    if (!isLoose) return qty.toStringAsFixed(0);
    if (qty < 1) {
      return '${(qty * 1000).round()}g';
    }
    return '${qty.toStringAsFixed(3).replaceAll(RegExp(r'\.?0+$'), '')}kg';
  }

  // Point 2: Naya/Latest item hamesha list ke sabse upar (index 0) add hoga
  void _insertOrMoveToTop(Product product, double qtyToAdd) {
    setState(() {
      int index = _cart.indexWhere(
          (item) => item.product.id != null && item.product.id == product.id);
      if (index != -1) {
        final existing = _cart.removeAt(index);
        existing.qty += qtyToAdd;
        _cart.insert(0, existing);
      } else {
        _cart.insert(0, CartItem(product: product, qty: qtyToAdd));
      }
      _searchCtrl.clear();
      _searchResults = [];
    });
  }

  void _addToCart(Product product) {
    if (product.stockQty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text('"${product.name}" ka stock 0 hai! Pehle stock add karein.'),
        ),
      );
      return;
    }

    // Point 4: Agar Loose (Kg/Gram) item hai toh Gram <-> Rupay Calculator kholein
    if (product.isLoose) {
      _showLooseWeightDialog(product);
      return;
    }

    int index = _cart.indexWhere((item) => item.product.id == product.id);
    double currentInCart = index != -1 ? _cart[index].qty : 0;

    if (currentInCart + 1 > product.stockQty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sirf ${product.stockQty.toInt()} pcs stock available hai!')),
      );
      return;
    }

    _insertOrMoveToTop(product, 1);
  }

  // Point 4: Loose Item Calculator (Gram daalo toh Rupay, Rupay daalo toh Gram)
  void _showLooseWeightDialog(Product product) {
    final gramCtrl = TextEditingController(text: '1000');
    final priceCtrl = TextEditingController(text: product.sellPrice.toStringAsFixed(2));
    bool isUpdating = false;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${product.name} (₹${product.sellPrice}/kg)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Available Stock: ${_formatQty(product.stockQty, true)}',
              style: const TextStyle(color: Colors.indigo, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: gramCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Weight (Gram me daalein, e.g. 250, 500)',
                suffixText: 'gram',
                border: OutlineInputBorder(),
              ),
              onChanged: (val) {
                if (isUpdating) return;
                isUpdating = true;
                double grams = double.tryParse(val) ?? 0;
                double calcPrice = (grams / 1000.0) * product.sellPrice;
                priceCtrl.text = calcPrice > 0 ? calcPrice.toStringAsFixed(2) : '';
                isUpdating = false;
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: priceCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Ya Rupay (₹ me daalein, e.g. 20, 50)',
                prefixText: '₹ ',
                border: OutlineInputBorder(),
              ),
              onChanged: (val) {
                if (isUpdating) return;
                isUpdating = true;
                double rupees = double.tryParse(val) ?? 0;
                double calcGrams =
                    product.sellPrice > 0 ? (rupees / product.sellPrice) * 1000.0 : 0;
                gramCtrl.text = calcGrams > 0 ? calcGrams.toStringAsFixed(0) : '';
                isUpdating = false;
              },
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: [100, 250, 500, 1000].map((g) {
                return ActionChip(
                  label: Text(g == 1000 ? '1 Kg' : '${g}g'),
                  onPressed: () {
                    gramCtrl.text = '$g';
                    double calcPrice = (g / 1000.0) * product.sellPrice;
                    priceCtrl.text = calcPrice.toStringAsFixed(2);
                  },
                );
              }).toList(),
            ),
          ],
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
            onPressed: () {
              double grams = double.tryParse(gramCtrl.text) ?? 0;
              double kgQty = grams / 1000.0;
              if (kgQty <= 0) return;

              int index = _cart.indexWhere((item) => item.product.id == product.id);
              double currentInCart = index != -1 ? _cart[index].qty : 0;

              if (currentInCart + kgQty > product.stockQty + 0.001) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Sirf ${_formatQty(product.stockQty, true)} stock available hai!'),
                  ),
                );
                return;
              }

              Navigator.pop(ctx);
              _insertOrMoveToTop(product, kgQty);
            },
            child: const Text('Bill Me Jodein'),
          ),
        ],
      ),
    );
  }

  // Point 5: Extra Item (Bina Stock Entry ke ₹2 toffee, ₹5 biscuit etc.)
  void _showExtraItemDialog() {
    final nameCtrl = TextEditingController(text: 'Extra Item');
    final priceCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Extra Item (No Stock)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Item Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: priceCtrl,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Rate (₹)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Qty',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepOrange,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              double rate = double.tryParse(priceCtrl.text) ?? 0;
              double qty = double.tryParse(qtyCtrl.text) ?? 1;
              if (rate <= 0 || qty <= 0) return;

              final extraProd = Product(
                id: null, // null/0 = Stock me minus nahi hoga
                name: nameCtrl.text.trim().isEmpty ? 'Extra Item' : nameCtrl.text.trim(),
                buyPrice: rate,
                sellPrice: rate,
                stockQty: 999999,
                isLoose: false,
              );

              setState(() {
                _cart.insert(0, CartItem(product: extraProd, qty: qty));
              });
              Navigator.pop(ctx);
            },
            child: const Text('Add to Bill'),
          ),
        ],
      ),
    );
  }

  // Point 1: PIN verify karke seedha Stock Page kholna (Cart safe rahega)
  Future<void> _quickAddNewStockProduct() async {
    bool verified = await PinDialogs.verifyOwnerPin(context);
    if (!verified || !mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StockScreen()),
    );

    // Wapas aate hi naye stock items load karein taaki turant search/scan ho sake
    await _loadProducts();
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
                    ? const Text('Koi paired Bluetooth device nahi mila.')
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

    // Reverse order me save karein taaki bill par pehla item pehle aur baad wala baad me dikhe
    final orderedCart = _cart.reversed.toList();
    final saleItems = orderedCart
        .map((c) => SaleItem(
              saleId: 0,
              productId: c.product.id ?? 0, // 0 = Extra item
              productName: c.product.name,
              qtySold: c.qty,
              sellPrice: c.product.sellPrice,
              profit: (c.product.sellPrice - c.product.buyPrice) * c.qty,
              isLoose: c.product.isLoose,
            ))
        .toList();

    int billNo = await DBHelper.instance.createSaleWithStockUpdate(sale, saleItems);

    setState(() {
      CartService.clear();
      _customerCtrl.text = CartService.customerName;
    });
    _loadProducts();

    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => ReceiptPreviewDialog(
          shopName: 'PT',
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
          // Search & Scan Row
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _onSearch,
                    decoration: InputDecoration(
                      hintText: 'Item search karein...',
                      prefixIcon: const Icon(Icons.search),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
                  ),
                  onPressed: _scanAndAdd,
                  child: const Icon(Icons.qr_code_scanner),
                ),
              ],
            ),
          ),

          // Point 1 & 5: "+ New Stock Item (PIN)" & "+ Extra Item" Quick Action Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.indigo,
                      side: const BorderSide(color: Colors.indigo),
                    ),
                    onPressed: _quickAddNewStockProduct,
                    icon: const Icon(Icons.add_box, size: 18),
                    label: const Text('+ New Stock Item', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.deepOrange,
                      side: const BorderSide(color: Colors.deepOrange),
                    ),
                    onPressed: _showExtraItemDialog,
                    icon: const Icon(Icons.playlist_add, size: 18),
                    label: const Text('+ Extra Item (₹)', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),

          // Search Results (Including 0 Stock items with Out of Stock badge)
          if (_searchResults.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 170),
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
                  final isOut = p.stockQty <= 0;
                  return ListTile(
                    dense: true,
                    title: Text(
                      p.name,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isOut ? Colors.red.shade800 : Colors.black,
                      ),
                    ),
                    subtitle: Text(
                      isOut
                          ? 'Rate: ₹${p.sellPrice} | Out of Stock (0)'
                          : 'Rate: ₹${p.sellPrice}${p.isLoose ? "/kg" : ""} | Stock: ${_formatQty(p.stockQty, p.isLoose)}',
                      style: TextStyle(
                        color: isOut ? Colors.red : Colors.black87,
                        fontWeight: isOut ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    trailing: Icon(
                      isOut ? Icons.block : Icons.add_circle,
                      color: isOut ? Colors.red : Colors.indigo,
                    ),
                    onTap: () => _addToCart(p),
                  );
                },
              ),
            ),

          // Cart List (Latest item on TOP, oldest at BOTTOM)
          Expanded(
            child: _cart.isEmpty
                ? const Center(child: Text('Cart khali hai. Item search, scan ya Extra Item add karein!'))
                : ListView.builder(
                    itemCount: _cart.length,
                    itemBuilder: (_, i) {
                      final item = _cart[i];
                      final isLoose = item.product.isLoose;
                      final itemTotal = item.product.sellPrice * item.qty;

                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        child: ListTile(
                          title: Text(
                            item.product.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '₹${item.product.sellPrice}${isLoose ? "/kg" : ""} x ${_formatQty(item.qty, isLoose)} = ₹${itemTotal.toStringAsFixed(2)}',
                          ),
                          trailing: isLoose
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit, color: Colors.indigo),
                                      onPressed: () {
                                        setState(() => _cart.removeAt(i));
                                        _showLooseWeightDialog(item.product);
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                                      onPressed: () => setState(() => _cart.removeAt(i)),
                                    ),
                                  ],
                                )
                              : Row(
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
                                    Text(
                                      item.qty.toStringAsFixed(0),
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.add_circle_outline, color: Colors.green),
                                      onPressed: () {
                                        if (item.product.id == null) {
                                          setState(() => item.qty++);
                                        } else {
                                          _addToCart(item.product);
                                        }
                                      },
                                    ),
                                  ],
                                ),
                        ),
                      );
                    },
                  ),
          ),

          // Checkout Footer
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
                        onChanged: (val) => CartService.customerName = val,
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
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => CartService.paymentMode = val);
                        }
                      },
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