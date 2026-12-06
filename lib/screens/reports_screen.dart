import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../models/product_model.dart';
import '../models/sale_model.dart';
import '../services/excel_service.dart';
import '../services/printer_service.dart';
import '../widgets/receipt_preview_dialog.dart';
import '../widgets/stock_preview_dialog.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  List<Sale> _allSales = [];
  List<Sale> _filteredSales = [];
  List<Product> _ascendingStockProducts = [];
  String _selectedFilter = 'Today';
  int? _maxStockFilter = 3;
  final TextEditingController _stockSearchCtrl = TextEditingController();
  String _stockSearchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final sales = await DBHelper.instance.getAllSales();
    final products = await DBHelper.instance.getAllProducts();

    products.sort((a, b) => a.stockQty.compareTo(b.stockQty));

    setState(() {
      _allSales = sales;
      _ascendingStockProducts = products;
      _applyFilter(_selectedFilter);
    });
  }

  // Point 6: Range Filter + Search Query dono ke hisab se Stock Order List filter karna
  List<Product> get _filteredStockProducts {
    return _ascendingStockProducts.where((p) {
      final matchesRange = _maxStockFilter == null || p.stockQty <= _maxStockFilter!;
      final matchesSearch = _stockSearchQuery.isEmpty ||
          p.name.toLowerCase().contains(_stockSearchQuery.toLowerCase()) ||
          p.barcode.contains(_stockSearchQuery);
      return matchesRange && matchesSearch;
    }).toList();
  }

  String _formatStock(Product p) {
    if (!p.isLoose) return '${p.stockQty.toInt()} pcs';
    return '${p.stockQty.toStringAsFixed(3).replaceAll(RegExp(r'\.?0+$'), '')} kg';
  }

  void _applyFilter(String filter) {
    _selectedFilter = filter;
    final now = DateTime.now();

    setState(() {
      if (filter == 'All') {
        _filteredSales = _allSales;
      } else {
        _filteredSales = _allSales.where((sale) {
          DateTime? saleDate = DateTime.tryParse(sale.dateTime.split(' ')[0]);
          if (saleDate == null) return false;

          if (filter == 'Today') {
            return saleDate.year == now.year &&
                saleDate.month == now.month &&
                saleDate.day == now.day;
          } else if (filter == 'Weekly') {
            return now.difference(saleDate).inDays <= 7;
          } else if (filter == 'Monthly') {
            return saleDate.year == now.year && saleDate.month == now.month;
          }
          return true;
        }).toList();
      }
    });
  }

  double get _totalRevenue =>
      _filteredSales.fold(0, (sum, s) => sum + s.totalAmount);

  double get _totalProfit =>
      _filteredSales.fold(0, (sum, s) => sum + s.totalProfit);

  Future<void> _exportExcel() async {
    try {
      String? savedPath = await ExcelService.exportReportToExcel(
        sales: _filteredSales,
        products: _ascendingStockProducts,
        reportTitle: '${_selectedFilter}_Report',
      );
      if (savedPath != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 4),
            content: Text('Excel Report Downloads/Files me save ho gayi hai!'),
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
  }

  Future<void> _reprintOldBill(Sale sale) async {
    final items = await DBHelper.instance.getSaleItems(sale.id!);
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => ReceiptPreviewDialog(
        shopName: 'PT',
        billNo: sale.id!,
        sale: sale,
        items: items,
      ),
    );
  }

  Future<void> _printStockOrderSlip() async {
    final listToPrint = _filteredStockProducts;
    if (listToPrint.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Is filter me koi item nahi hai!')),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (_) => StockPreviewDialog(
        shopName: 'PT',
        filterLabel: _maxStockFilter == null ? 'All Stock' : '0 - $_maxStockFilter',
        products: listToPrint,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayStockList = _filteredStockProducts;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Owner Reports & Stock List'),
          backgroundColor: Colors.indigo,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadData,
            )
          ],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amber,
            tabs: [
              Tab(icon: Icon(Icons.receipt_long), text: 'Sales Report'),
              Tab(icon: Icon(Icons.low_priority), text: 'Stock Order List'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // ================= TAB 1: SALES REPORT =================
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: ['Today', 'Weekly', 'Monthly', 'All'].map((filter) {
                      final isSelected = _selectedFilter == filter;
                      return ChoiceChip(
                        label: Text(filter),
                        selected: isSelected,
                        selectedColor: Colors.indigo,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) => _applyFilter(filter),
                      );
                    }).toList(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Card(
                          color: Colors.blue.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              children: [
                                const Text('Total Sale', style: TextStyle(fontSize: 14)),
                                const SizedBox(height: 4),
                                Text(
                                  '₹${_totalRevenue.toStringAsFixed(2)}',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blue),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Card(
                          color: Colors.green.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              children: [
                                const Text('Net Profit', style: TextStyle(fontSize: 14)),
                                const SizedBox(height: 4),
                                Text(
                                  '₹${_totalProfit.toStringAsFixed(2)}',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: _exportExcel,
                      icon: const Icon(Icons.save_alt),
                      label: Text('Save "$_selectedFilter" Excel (.xlsx) to Downloads'),
                    ),
                  ),
                ),
                Expanded(
                  child: _filteredSales.isEmpty
                      ? const Center(child: Text('Is period me koi sale nahi hui.'))
                      : ListView.builder(
                          itemCount: _filteredSales.length,
                          itemBuilder: (_, i) {
                            final sale = _filteredSales[i];
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: Colors.indigo,
                                  foregroundColor: Colors.white,
                                  child: Text('#${sale.id}'),
                                ),
                                title: Text('${sale.customerName} (${sale.paymentMode})'),
                                subtitle: Text(sale.dateTime),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '₹${sale.totalAmount.toStringAsFixed(2)}',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                        ),
                                        Text(
                                          'Profit: ₹${sale.totalProfit.toStringAsFixed(2)}',
                                          style: const TextStyle(color: Colors.green, fontSize: 12),
                                        ),
                                      ],
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.receipt_long, color: Colors.indigo),
                                      tooltip: 'Preview / Save / Print Bill',
                                      onPressed: () => _reprintOldBill(sale),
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

            // ================= TAB 2: STOCK ORDER LIST =================
            Column(
              children: [
                // Point 6: Search Bar in Stock Order List
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                  child: TextField(
                    controller: _stockSearchCtrl,
                    onChanged: (val) => setState(() => _stockSearchQuery = val),
                    decoration: InputDecoration(
                      hintText: 'Stock list me item search karein...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _stockSearchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _stockSearchCtrl.clear();
                                setState(() => _stockSearchQuery = '');
                              },
                            )
                          : null,
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 8, right: 8),
                  child: Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('0 - 3'),
                        selected: _maxStockFilter == 3,
                        selectedColor: Colors.deepOrange,
                        labelStyle: TextStyle(
                          color: _maxStockFilter == 3 ? Colors.white : Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) => setState(() => _maxStockFilter = 3),
                      ),
                      ChoiceChip(
                        label: const Text('0 - 5'),
                        selected: _maxStockFilter == 5,
                        selectedColor: Colors.deepOrange,
                        labelStyle: TextStyle(
                          color: _maxStockFilter == 5 ? Colors.white : Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) => setState(() => _maxStockFilter = 5),
                      ),
                      ChoiceChip(
                        label: const Text('0 - 10'),
                        selected: _maxStockFilter == 10,
                        selectedColor: Colors.deepOrange,
                        labelStyle: TextStyle(
                          color: _maxStockFilter == 10 ? Colors.white : Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) => setState(() => _maxStockFilter = 10),
                      ),
                      ChoiceChip(
                        label: const Text('All Stock'),
                        selected: _maxStockFilter == null,
                        selectedColor: Colors.indigo,
                        labelStyle: TextStyle(
                          color: _maxStockFilter == null ? Colors.white : Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) => setState(() => _maxStockFilter = null),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepOrange,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: _printStockOrderSlip,
                      icon: const Icon(Icons.visibility),
                      label: Text(
                        'Preview & Print List (${displayStockList.length} Items - ${PrinterService.isTwoInch ? "2\"" : "3\""})',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Product Name (Ascending Order)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                      Text('Bacha Stock', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                    ],
                  ),
                ),
                Expanded(
                  child: displayStockList.isEmpty
                      ? const Center(child: Text('Koi item nahi mila!'))
                      : ListView.builder(
                          itemCount: displayStockList.length,
                          itemBuilder: (_, i) {
                            final prod = displayStockList[i];
                            final isLow = prod.stockQty <= 5;
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: isLow ? Colors.red.shade100 : Colors.green.shade100,
                                  child: Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: isLow ? Colors.red.shade900 : Colors.green.shade900,
                                    ),
                                  ),
                                ),
                                title: Text(prod.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text('Buy: ₹${prod.buyPrice} | Sell: ₹${prod.sellPrice}${prod.isLoose ? "/kg" : ""}'),
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: isLow ? Colors.red.shade100 : Colors.green.shade100,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _formatStock(prod),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: isLow ? Colors.red.shade900 : Colors.green.shade900,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}