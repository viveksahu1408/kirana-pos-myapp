import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import '../models/product_model.dart';
import '../models/sale_model.dart';

class ExcelService {
  static Future<String?> exportReportToExcel({
    required List<Sale> sales,
    required List<Product> products,
    required String reportTitle,
  }) async {
    var excel = Excel.createExcel();

    // ================= SHEET 1: SALES REPORT =================
    Sheet salesSheet = excel['Sales_Report'];
    excel.delete('Sheet1'); // Default khali sheet hatayein

    salesSheet.appendRow([
      TextCellValue('Bill No'),
      TextCellValue('Date & Time'),
      TextCellValue('Customer Name'),
      TextCellValue('Payment Mode'),
      TextCellValue('Total Sale (Rs)'),
      TextCellValue('Net Profit (Rs)'),
    ]);

    double grandSale = 0;
    double grandProfit = 0;

    for (var sale in sales) {
      grandSale += sale.totalAmount;
      grandProfit += sale.totalProfit;

      salesSheet.appendRow([
        IntCellValue(sale.id ?? 0),
        TextCellValue(sale.dateTime),
        TextCellValue(sale.customerName),
        TextCellValue(sale.paymentMode),
        DoubleCellValue(sale.totalAmount),
        DoubleCellValue(sale.totalProfit),
      ]);
    }

    salesSheet.appendRow([TextCellValue('')]);
    salesSheet.appendRow([
      TextCellValue('TOTAL'),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      DoubleCellValue(grandSale),
      DoubleCellValue(grandProfit),
    ]);

    // ================= SHEET 2: CURRENT STOCK =================
    Sheet stockSheet = excel['Current_Stock'];
    stockSheet.appendRow([
      TextCellValue('Product ID'),
      TextCellValue('Product Name'),
      TextCellValue('Barcode'),
      TextCellValue('Buy Price (Rs)'),
      TextCellValue('Sell Price (Rs)'),
      TextCellValue('Remaining Stock'),
    ]);

    for (var prod in products) {
      stockSheet.appendRow([
        IntCellValue(prod.id ?? 0),
        TextCellValue(prod.name),
        TextCellValue(prod.barcode.isEmpty ? 'N/A' : prod.barcode),
        DoubleCellValue(prod.buyPrice),
        DoubleCellValue(prod.sellPrice),
        IntCellValue(prod.stockQty),
      ]);
    }

    // Excel ko bytes me convert karke Android ke Official Save Dialog se Downloads me save karna
    var fileBytes = excel.save();
    if (fileBytes == null) {
      throw Exception('Excel file generate nahi ho payi!');
    }

    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final fileName = 'YPMart_${reportTitle}_$dateStr.xlsx';

    String? outputFile = await FilePicker.platform.saveFile(
      dialogTitle: 'Excel Report Kahan Save Karein?',
      fileName: fileName,
      bytes: Uint8List.fromList(fileBytes),
    );

    return outputFile;
  }
}