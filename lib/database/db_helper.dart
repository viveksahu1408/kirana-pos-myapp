import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/product_model.dart';
import '../models/sale_model.dart';

class DBHelper {
  static final DBHelper instance = DBHelper._init();
  static Database? _database;

  DBHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('ypmart_offline.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2, // Version 2 kiya taaki purane phone me bhi settings table ban jaye
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _createDB(Database db, int version) async {
    // 1. Products Table
    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        barcode TEXT,
        buy_price REAL NOT NULL,
        sell_price REAL NOT NULL,
        stock_qty INTEGER NOT NULL
      )
    ''');

    // 2. Sales (Bills) Table
    await db.execute('''
      CREATE TABLE sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date_time TEXT NOT NULL,
        customer_name TEXT,
        total_amount REAL NOT NULL,
        total_profit REAL NOT NULL,
        payment_mode TEXT
      )
    ''');

    // 3. Sale Items Table
    await db.execute('''
      CREATE TABLE sale_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        qty_sold INTEGER NOT NULL,
        sell_price REAL NOT NULL,
        profit REAL NOT NULL,
        FOREIGN KEY (sale_id) REFERENCES sales (id)
      )
    ''');

    // 4. App Settings Table (Owner PIN ke liye)
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    await db.insert('settings', {'key': 'owner_pin', 'value': '1234'});
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS settings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )
      ''');
      await db.insert(
        'settings',
        {'key': 'owner_pin', 'value': '1234'},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  // ================= OWNER PIN OPERATIONS =================

  Future<String> getOwnerPin() async {
    final db = await instance.database;
    final res = await db.query('settings', where: 'key = ?', whereArgs: ['owner_pin']);
    if (res.isNotEmpty) {
      return res.first['value'] as String;
    }
    return '1234';
  }

  Future<void> updateOwnerPin(String newPin) async {
    final db = await instance.database;
    await db.insert(
      'settings',
      {'key': 'owner_pin', 'value': newPin},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ================= PRODUCT OPERATIONS =================

  Future<int> insertProduct(Product product) async {
    final db = await instance.database;
    return await db.insert('products', product.toMap());
  }

  Future<List<Product>> getAllProducts() async {
    final db = await instance.database;
    final result = await db.query('products', orderBy: 'name ASC');
    return result.map((json) => Product.fromMap(json)).toList();
  }

  Future<int> updateProduct(Product product) async {
    final db = await instance.database;
    return await db.update(
      'products',
      product.toMap(),
      where: 'id = ?',
      whereArgs: [product.id],
    );
  }

  Future<int> deleteProduct(int id) async {
    final db = await instance.database;
    return await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  // ================= BILLING & AUTO STOCK MINUS =================

  Future<int> createSaleWithStockUpdate(Sale sale, List<SaleItem> items) async {
    final db = await instance.database;

    return await db.transaction((txn) async {
      int saleId = await txn.insert('sales', sale.toMap());

      for (var item in items) {
        await txn.insert('sale_items', {
          'sale_id': saleId,
          'product_id': item.productId,
          'product_name': item.productName,
          'qty_sold': item.qtySold,
          'sell_price': item.sellPrice,
          'profit': item.profit,
        });

        await txn.rawUpdate(
          'UPDATE products SET stock_qty = stock_qty - ? WHERE id = ?',
          [item.qtySold, item.productId],
        );
      }

      return saleId;
    });
  }

  // ================= REPORTS QUERIES =================

  Future<List<Sale>> getAllSales() async {
    final db = await instance.database;
    final result = await db.query('sales', orderBy: 'id DESC');
    return result.map((json) => Sale.fromMap(json)).toList();
  }

  Future<List<SaleItem>> getSaleItems(int saleId) async {
    final db = await instance.database;
    final result = await db.query('sale_items', where: 'sale_id = ?', whereArgs: [saleId]);
    return result.map((json) => SaleItem.fromMap(json)).toList();
  }
}