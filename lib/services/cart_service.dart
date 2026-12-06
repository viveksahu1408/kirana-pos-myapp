import '../models/product_model.dart';

class CartItem {
  final Product product;
  double qty; // Piece count ya Kg (e.g. 0.250 kg)
  CartItem({required this.product, required this.qty});
}

class CartService {
  static final List<CartItem> items = [];
  static String customerName = 'Cash';
  static String paymentMode = 'Cash';

  static void clear() {
    items.clear();
    customerName = 'Cash';
    paymentMode = 'Cash';
  }
}