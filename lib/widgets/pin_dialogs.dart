import 'package:flutter/material.dart';
import '../database/db_helper.dart';

class PinDialogs {
  // 1. Stock ya Reports kholne se pehle PIN check karne ka dialog
  static Future<bool> verifyOwnerPin(BuildContext context) async {
    final pinCtrl = TextEditingController();
    String? errorText;
    bool isVerified = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.lock, color: Colors.indigo),
              SizedBox(width: 8),
              Text('Owner PIN Dalein'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('This is only for administrative'),
              const SizedBox(height: 12),
              TextField(
                controller: pinCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                autofocus: true,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, letterSpacing: 8, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  hintText: '••••',
                  errorText: errorText,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo, foregroundColor: Colors.white),
              onPressed: () async {
                String savedPin = await DBHelper.instance.getOwnerPin();
                if (pinCtrl.text.trim() == savedPin) {
                  isVerified = true;
                  if (context.mounted) Navigator.pop(ctx);
                } else {
                  setDialogState(() {
                    errorText = 'Galat PIN! Dobara try karein.';
                    pinCtrl.clear();
                  });
                }
              },
              child: const Text('Unlock'),
            ),
          ],
        ),
      ),
    );

    return isVerified;
  }

  // 2. Owner ko apna PIN change karne ka dialog
  static Future<void> showChangePinDialog(BuildContext context) async {
    final oldPinCtrl = TextEditingController();
    final newPinCtrl = TextEditingController();
    String? errorMsg;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Owner PIN Change Karein'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: oldPinCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                decoration: const InputDecoration(
                  labelText: 'Purana 4-Digit PIN',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: newPinCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                decoration: InputDecoration(
                  labelText: 'Naya 4-Digit PIN',
                  errorText: errorMsg,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo, foregroundColor: Colors.white),
              onPressed: () async {
                String savedPin = await DBHelper.instance.getOwnerPin();
                if (oldPinCtrl.text.trim() != savedPin) {
                  setDialogState(() => errorMsg = 'Purana PIN galat hai!');
                  return;
                }
                if (newPinCtrl.text.trim().length != 4) {
                  setDialogState(() => errorMsg = 'Naya PIN 4 digits ka hona chahiye!');
                  return;
                }

                await DBHelper.instance.updateOwnerPin(newPinCtrl.text.trim());
                if (context.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Owner PIN safaltapurvak badal gaya!')),
                  );
                }
              },
              child: const Text('Save New PIN'),
            ),
          ],
        ),
      ),
    );
  }
}