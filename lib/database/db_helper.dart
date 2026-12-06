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
      version: 3,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        barcode TEXT,
        buy_price REAL NOT NULL,
        sell_price REAL NOT NULL,
        stock_qty REAL NOT NULL,
        is_loose INTEGER NOT NULL DEFAULT 0
      )
    ''');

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

    await db.execute('''
      CREATE TABLE sale_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        qty_sold REAL NOT NULL,
        sell_price REAL NOT NULL,
        profit REAL NOT NULL,
        is_loose INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (sale_id) REFERENCES sales (id)
      )
    ''');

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
    if (oldVersion < 3) {
      try {
        await db.execute('ALTER TABLE products ADD COLUMN is_loose INTEGER NOT NULL DEFAULT 0');
      } catch (_) {}
      try {
        await db.execute('ALTER TABLE sale_items ADD COLUMN is_loose INTEGER NOT NULL DEFAULT 0');
      } catch (_) {}
    }
  }

  // ================= PIN SETTINGS =================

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
          'is_loose': item.isLoose ? 1 : 0,
        });

        // Agar productId > 0 hai tabhi stock minus karein (0 = Extra Item skip)
        if (item.productId > 0) {
          await txn.rawUpdate(
            'UPDATE products SET stock_qty = MAX(0, stock_qty - ?) WHERE id = ?',
            [item.qtySold, item.productId],
          );
        }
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