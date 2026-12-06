class Sale {
  final int? id;
  final String dateTime;
  final String customerName;
  final double totalAmount;
  final double totalProfit;
  final String paymentMode;

  Sale({
    this.id,
    required this.dateTime,
    this.customerName = 'Walk-in Customer',
    required this.totalAmount,
    required this.totalProfit,
    this.paymentMode = 'Cash',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date_time': dateTime,
      'customer_name': customerName,
      'total_amount': totalAmount,
      'total_profit': totalProfit,
      'payment_mode': paymentMode,
    };
  }

  factory Sale.fromMap(Map<String, dynamic> map) {
    return Sale(
      id: map['id'],
      dateTime: map['date_time'],
      customerName: map['customer_name'] ?? 'Walk-in Customer',
      totalAmount: (map['total_amount'] as num).toDouble(),
      totalProfit: (map['total_profit'] as num).toDouble(),
      paymentMode: map['payment_mode'] ?? 'Cash',
    );
  }
}

class SaleItem {
  final int? id;
  final int saleId;
  final int productId; // 0 = Extra Item (Stock me entry nahi)
  final String productName;
  final double qtySold;
  final double sellPrice;
  final double profit;
  final bool isLoose;

  SaleItem({
    this.id,
    required this.saleId,
    required this.productId,
    required this.productName,
    required this.qtySold,
    required this.sellPrice,
    required this.profit,
    this.isLoose = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sale_id': saleId,
      'product_id': productId,
      'product_name': productName,
      'qty_sold': qtySold,
      'sell_price': sellPrice,
      'profit': profit,
      'is_loose': isLoose ? 1 : 0,
    };
  }

  factory SaleItem.fromMap(Map<String, dynamic> map) {
    return SaleItem(
      id: map['id'],
      saleId: map['sale_id'],
      productId: map['product_id'],
      productName: map['product_name'],
      qtySold: (map['qty_sold'] as num).toDouble(),
      sellPrice: (map['sell_price'] as num).toDouble(),
      profit: (map['profit'] as num).toDouble(),
      isLoose: (map['is_loose'] ?? 0) == 1,
    );
  }
}