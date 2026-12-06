import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import '../models/product_model.dart';
import '../models/sale_model.dart';

class PrinterService {
  static final BlueThermalPrinter bluetooth = BlueThermalPrinter.instance;
  static BluetoothDevice? connectedDevice;

  static bool isTwoInch = true;
  static String get _divider => isTwoInch ? '-' * 32 : '-' * 48;

  static Future<List<BluetoothDevice>> getPairedDevices() async {
    try {
      return await bluetooth.getBondedDevices();
    } catch (e) {
      return [];
    }
  }

  static Future<bool> connectPrinter(BluetoothDevice device) async {
    try {
      bool? isConnected = await bluetooth.isConnected;
      if (isConnected == true) {
        await bluetooth.disconnect();
        await Future.delayed(const Duration(milliseconds: 500));
      }
      await bluetooth.connect(device);
      connectedDevice = device;
      return true;
    } catch (e) {
      connectedDevice = null;
      return false;
    }
  }

  static Future<void> _ensureConnected() async {
    bool? isConnected = await bluetooth.isConnected;
    if (isConnected != true) {
      if (connectedDevice != null) {
        await bluetooth.connect(connectedDevice!);
      } else {
        throw Exception('Printer connected nahi hai!');
      }
    }
  }

  static Future<void> printReceipt({
    String shopName = 'PT',
    String shopAddress = '',
    String shopPhone = '',
    required int billNo,
    required Sale sale,
    required List<SaleItem> items,
  }) async {
    await _ensureConnected();

     bluetooth.printNewLine();
    bluetooth.printCustom('Date: ${sale.dateTime}', 0, 1);
    bluetooth.printCustom(shopName, 2, 1);
    if (shopAddress.isNotEmpty) bluetooth.printCustom(shopAddress, 0, 1);
    if (shopPhone.isNotEmpty) bluetooth.printCustom('Ph: $shopPhone', 0, 1);
    bluetooth.printCustom(_divider, 0, 1);

    bluetooth.printLeftRight('Bill: #$billNo', sale.paymentMode, 1);
    bluetooth.printCustom('Cust: ${sale.customerName}', 0, 0);
    bluetooth.printCustom(_divider, 0, 1);

    bluetooth.printLeftRight('# Item (Qty x Rate)', 'Total', 1);
    bluetooth.printCustom(_divider, 0, 1);

    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      double itemTotal = item.qtySold * item.sellPrice;
      String qtyLabel = item.isLoose
          ? (item.qtySold < 1
              ? '${(item.qtySold * 1000).round()}g'
              : '${item.qtySold.toStringAsFixed(3).replaceAll(RegExp(r'\.?0+$'), '')}kg')
          : item.qtySold.toStringAsFixed(0);

      bluetooth.printCustom('${i + 1}. ${item.productName}', 2, 0);
      bluetooth.printLeftRight(
        '   $qtyLabel x ${item.sellPrice.toStringAsFixed(0)}',
        'Rs ${itemTotal.toStringAsFixed(2)}',
        0,
      );
    }

    bluetooth.printCustom(_divider, 0, 1);
    bluetooth.printLeftRight(
      'Items: ${items.length}  TOTAL:',
      'Rs ${sale.totalAmount.toStringAsFixed(2)}',
      1,
    );
    bluetooth.printCustom(_divider, 0, 1);
    bluetooth.printCustom('Thank You! Visit Again', 1, 1);
    bluetooth.printNewLine();
    bluetooth.printNewLine();
    bluetooth.printNewLine();
  }

  static Future<void> printStockList({
    String shopName = 'PT',
    required List<Product> products,
  }) async {
    await _ensureConnected();

    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    bluetooth.printNewLine();
    bluetooth.printCustom(shopName, 2, 1);
    bluetooth.printCustom('STOCK ORDER LIST', 1, 1);
    bluetooth.printCustom('Date: $dateStr', 0, 1);
    bluetooth.printCustom(_divider, 0, 1);

    bluetooth.printLeftRight('# Product Name', 'Bacha', 1);
    bluetooth.printCustom(_divider, 0, 1);

    for (int i = 0; i < products.length; i++) {
      final prod = products[i];
      String stockLabel = prod.isLoose
          ? '${prod.stockQty.toStringAsFixed(3).replaceAll(RegExp(r'\.?0+$'), '')} kg'
          : '${prod.stockQty.toInt()} pcs';

      bluetooth.printLeftRight(
        '${i + 1}. ${prod.name}',
        stockLabel,
        0,
      );
    }

    bluetooth.printCustom(_divider, 0, 1);
    bluetooth.printCustom('Total Items: ${products.length}', 1, 1);
    bluetooth.printNewLine();
    bluetooth.printNewLine();
    bluetooth.printNewLine();
  }
}