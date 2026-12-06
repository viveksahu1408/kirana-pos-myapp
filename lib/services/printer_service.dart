import 'dart:typed_data';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:image/image.dart' as img;

class PrinterService {
  static final BlueThermalPrinter bluetooth = BlueThermalPrinter.instance;
  static BluetoothDevice? connectedDevice;

  static bool isTwoInch = true;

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

  // Hindi + English dono ko image ke roop me exact print karne ke liye
  static Future<void> printReceiptImage(Uint8List pngBytes) async {
    await _ensureConnected();

    final decoded = img.decodeImage(pngBytes);
    if (decoded == null) {
      throw Exception('Receipt image decode nahi ho payi!');
    }

    // 2-inch (58mm) printer ki exact print width = 384px, 3-inch (80mm) = 576px
    final int targetWidth = isTwoInch ? 384 : 576;
    final resized = img.copyResize(decoded, width: targetWidth);

    // Pure white background par composite karein taaki transparent pixels black na chhapein
    final whiteBg = img.Image(width: resized.width, height: resized.height);
    img.fill(whiteBg, color: img.ColorRgb8(255, 255, 255));
    img.compositeImage(whiteBg, resized);

    final finalBytes = Uint8List.fromList(img.encodePng(whiteBg));

    bluetooth.printNewLine();
    await bluetooth.printImageBytes(finalBytes);
    bluetooth.printNewLine();
    bluetooth.printNewLine();
    bluetooth.printNewLine();
  }
}