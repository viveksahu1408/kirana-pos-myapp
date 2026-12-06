import 'package:flutter/material.dart';
import 'screens/billing_screen.dart';
import 'screens/stock_screen.dart';
import 'screens/reports_screen.dart';
import 'widgets/pin_dialogs.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const YPMartOfflineApp());
}

class YPMartOfflineApp extends StatelessWidget {
  const YPMartOfflineApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'YPMart Offline POS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const MainNavigationScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;
  bool _isOwnerUnlocked = false;

  final List<Widget> _screens = [
    const BillingScreen(),
    const StockScreen(),
    const ReportsScreen(),
  ];

  Future<void> _onTabTapped(int index) async {
    // Index 0 = Billing (Sabke liye open, aur yahan aate hi owner section wapas lock ho jayega)
    if (index == 0) {
      setState(() {
        _currentIndex = 0;
        _isOwnerUnlocked = false;
      });
      return;
    }

    // Index 1 (Stock) ya Index 2 (Reports) ke liye Owner PIN check karo
    if (_isOwnerUnlocked) {
      setState(() => _currentIndex = index);
    } else {
      bool verified = await PinDialogs.verifyOwnerPin(context);
      if (verified) {
        setState(() {
          _isOwnerUnlocked = true;
          _currentIndex = index;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _onTabTapped,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.point_of_sale),
            label: 'Billing',
          ),
          NavigationDestination(
            icon: Icon(_isOwnerUnlocked ? Icons.inventory_2 : Icons.lock_outline),
            label: 'Stock',
          ),
          NavigationDestination(
            icon: Icon(_isOwnerUnlocked ? Icons.bar_chart : Icons.lock_outline),
            label: 'Reports',
          ),
        ],
      ),
    );
  }
}