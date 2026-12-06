class Product {
  final int? id;
  final String name;
  final String barcode;
  final double buyPrice;
  final double sellPrice;
  final double stockQty; // Pcs ya Kg (e.g. 5.500 kg)
  final bool isLoose;    // true = Kg/Gram wala item, false = Piece wala item

  Product({
    this.id,
    required this.name,
    this.barcode = '',
    required this.buyPrice,
    required this.sellPrice,
    required this.stockQty,
    this.isLoose = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'barcode': barcode,
      'buy_price': buyPrice,
      'sell_price': sellPrice,
      'stock_qty': stockQty,
      'is_loose': isLoose ? 1 : 0,
    };
  }

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'],
      name: map['name'],
      barcode: map['barcode'] ?? '',
      buyPrice: (map['buy_price'] as num).toDouble(),
      sellPrice: (map['sell_price'] as num).toDouble(),
      stockQty: (map['stock_qty'] as num).toDouble(),
      isLoose: (map['is_loose'] ?? 0) == 1,
    );
  }
}