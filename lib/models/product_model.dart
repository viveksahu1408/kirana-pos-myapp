class Product {
  final int? id;
  final String name;
  final String barcode;
  final double buyPrice;
  final double sellPrice;
  final int stockQty;

  Product({
    this.id,
    required this.name,
    this.barcode = '',
    required this.buyPrice,
    required this.sellPrice,
    required this.stockQty,
  });

  // Database me save karne ke liye Map me badalna
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'barcode': barcode,
      'buy_price': buyPrice,
      'sell_price': sellPrice,
      'stock_qty': stockQty,
    };
  }

  // Database se padhne ke liye Object me badalna
  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'],
      name: map['name'],
      barcode: map['barcode'] ?? '',
      buyPrice: (map['buy_price'] as num).toDouble(),
      sellPrice: (map['sell_price'] as num).toDouble(),
      stockQty: map['stock_qty'] as int,
    );
  }
}