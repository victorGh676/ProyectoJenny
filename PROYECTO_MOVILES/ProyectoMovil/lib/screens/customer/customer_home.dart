import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:proyectomovil/config/theme.dart';
import 'package:proyectomovil/models/customer.dart';
import 'package:proyectomovil/models/orderdetail.dart';
import 'package:proyectomovil/models/product.dart';
import '../../services/api_service.dart';
import 'package:intl/intl.dart';
import 'package:flutter_stripe/flutter_stripe.dart' hide Card;

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  final _api = ApiService();
  int _selectedIndex = 0;
  final List<OrderDetail> _cart = [];

  Customer? _myCustomerProfile;
  Uint8List? _myProfileImageBytes; // ✅ Caché de la imagen de perfil para evitar recargas

  final _addressCtrl = TextEditingController(text: "Mi Domicilio");
  final _cityCtrl = TextEditingController(text: "Quito");
  final _countryCtrl = TextEditingController(text: "Ecuador");
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _autoSelectClient();
  }

  Uint8List? _getProfileImageBytes(String? base64String) {
    if (base64String == null || base64String.isEmpty) return null;
    try {
      final cleanBase64 = base64String.contains(',')
          ? base64String.split(',').last
          : base64String;
      return base64Decode(cleanBase64);
    } catch (e) {
      return null;
    }
  }

  void _autoSelectClient() async {
    final prefs = await SharedPreferences.getInstance();
    final myName = prefs.getString('fullName') ?? '';
    final myEmail = prefs.getString('email') ?? '';
    final myCustomerId = prefs.getString('customerId') ?? '';

    try {
      if (myCustomerId.isNotEmpty) {
        final customer = await _api.getCustomerById(myCustomerId);
        if (customer != null) {
          if (mounted) {
            setState(() {
              _myCustomerProfile = customer;
              _myProfileImageBytes = _getProfileImageBytes(customer.profilePictureBase64);
            });
          }
          return;
        }
      }

      final customers = await _api.getCustomers(myName);
      final myClient = customers.firstWhere(
        (c) => c.name.toLowerCase().trim() == myName.toLowerCase().trim(),
        orElse: () => Customer(
          id: "TEMP1",
          name: myName.isEmpty ? "Cliente Nuevo" : myName,
          email: myEmail.isEmpty ? "cliente@example.com" : myEmail,
          currentBalance: 500.00,
        ),
      );

      if (mounted) {
        setState(() {
          _myCustomerProfile = myClient;
          _myProfileImageBytes = _getProfileImageBytes(myClient.profilePictureBase64);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _myCustomerProfile = Customer(
            id: "TEMP1",
            name: myName.isEmpty ? "Cliente Nuevo" : myName,
            email: myEmail.isEmpty ? "cliente@example.com" : myEmail,
            currentBalance: 500.00,
          );
        });
      }
    }
  }

  void _addToCart(Product product) {
    setState(() {
      final alreadyInCart = _cart.any((item) => item.productId == product.id);

      if (alreadyInCart) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("⚠️ ${product.name} ya está en tu carrito"),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 2),
            action: SnackBarAction(
              label: "VER CARRITO",
              textColor: Colors.white,
              onPressed: () => setState(() => _selectedIndex = 1),
            ),
          ),
        );
      } else {
        if (product.unitsInStock > 0) {
          _cart.add(
            OrderDetail(
              productId: product.id,
              productName: product.name,
              unitPrice: product.unitPrice,
              quantity: 1,
              maxStock: product.unitsInStock,
            ),
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("✅ Agregado: ${product.name}"),
              backgroundColor: AppTheme.success,
              duration: const Duration(milliseconds: 800),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Producto agotado"),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    });
  }

  void _removeFromCart(int index) {
    setState(() => _cart.removeAt(index));
  }

  void _updateCartQuantity(int index, int newQty) {
    setState(() {
      _cart[index].quantity = newQty;
    });
  }

  void _processOrder() async {
  if (_cart.isEmpty) return _showError("Carrito vacío");

  final prefs = await SharedPreferences.getInstance();
  final realCustomerId = prefs.getString('customerId') ?? '';

  if (realCustomerId.isEmpty) {
    return _showError("Error: No se encontró el ID del cliente");
  }

  setState(() => _loading = true);

  try {
    // 1. Calcular total
    final subtotal = _cart.fold(0.0, (sum, item) => sum + item.subtotal);
    final total    = subtotal * 1.15;

    // 2. Obtener clientSecret del backend
    final clientSecret = await _api.createPaymentIntent(total);
    if (clientSecret == null) {
      return _showError("Error al iniciar el pago");
    }

    // 3. Mostrar PaymentSheet de Stripe
    await Stripe.instance.initPaymentSheet(
      paymentSheetParameters: SetupPaymentSheetParameters(
        paymentIntentClientSecret: clientSecret,
        merchantDisplayName: 'NorthWind Store',
        style: ThemeMode.light,
      ),
    );

    await Stripe.instance.presentPaymentSheet();

    // 4. Pago exitoso → crear orden
    final orderId = await _api.createOrder(
      realCustomerId.trim(),
      _cart,
      _addressCtrl.text,
      _cityCtrl.text,
      _countryCtrl.text,
    );

    if (mounted) {
      setState(() => _cart.clear());
      context.push('/invoice/$orderId');
    }

  } on StripeException catch (e) {
    if (e.error.code == FailureCode.Canceled) {
      // Usuario canceló — no mostrar error
    } else {
      _showError("Error de pago: ${e.error.localizedMessage}");
    }
  } catch (e) {
    _showError("Error: $e");
  } finally {
    if (mounted) setState(() => _loading = false);
  }
}
  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  Widget _getBody() {
    switch (_selectedIndex) {
      case 0:
        return _ProductCatalog(api: _api, onAdd: _addToCart);
      case 1:
        return _CartView(
          cart: _cart,
          client: _myCustomerProfile,
          addressCtrl: _addressCtrl,
          cityCtrl: _cityCtrl,
          countryCtrl: _countryCtrl,
          loading: _loading,
          onRemove: _removeFromCart,
          onCheckout: _processOrder,
          onUpdateQuantity: _updateCartQuantity,
        );
      case 2:
        return _OrdersHistoryView(
          api: _api,
          customerId: _myCustomerProfile?.id ?? "",
        );
      default:
        return const Center(child: Text("Vista no encontrada"));
    }
  }

  String _getTitle() {
    switch (_selectedIndex) {
      case 0:
        return "Productos";
      case 1:
        return "Mi Carrito";
      case 2:
        return "Mis Pedidos";
      default:
        return "NorthWind";
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_getTitle()),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: InkWell(
              onTap: () => context.push('/customer-profile'),
              customBorder: const CircleBorder(),
              child: CircleAvatar(
                radius: 20,
                backgroundColor: Colors.grey.shade200,
                // ✅ Usamos la imagen cacheada, no recalculamos en cada build
                backgroundImage: _myProfileImageBytes != null
                    ? MemoryImage(_myProfileImageBytes!)
                    : null,
                child: _myProfileImageBytes == null
                    ? const Icon(Icons.person, color: Colors.grey)
                    : null,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar Sesión',
            onPressed: () {
              context.go('/login');
            },
          ),
        ],
      ),
      body: _getBody(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.store),
            label: "Tienda",
          ),
          BottomNavigationBarItem(
            icon: Badge(
              isLabelVisible: _cart.isNotEmpty,
              label: Text('${_cart.length}'),
              child: const Icon(Icons.shopping_cart),
            ),
            label: "Carrito",
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long),
            label: "Pedidos",
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// VISTA HISTORIAL PEDIDOS
// -----------------------------------------------------------------------------
class _OrdersHistoryView extends StatefulWidget {
  final ApiService api;
  final String customerId;

  const _OrdersHistoryView({required this.api, required this.customerId});

  @override
  State<_OrdersHistoryView> createState() => _OrdersHistoryViewState();
}

class _OrdersHistoryViewState extends State<_OrdersHistoryView> {
  // Eliminamos _searchField ya que siempre será 'orderId'
  List<dynamic> _orders = [];
  bool _loading = true;
  
  // Controladores y Debounce
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  // Filtros de fecha
  DateTime? _fromDate;
  DateTime? _toDate;

  @override
  void initState() {
    super.initState();
    _fetchOrders();
  }

  void _onSearch(String val) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    // 600ms para no saturar el servidor al teclear
    _debounce = Timer(const Duration(milliseconds: 600), _fetchOrders);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _OrdersHistoryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.customerId != oldWidget.customerId) {
      _fetchOrders();
    }
  }

  // Lógica para seleccionar fechas
  Future<void> _selectDate(BuildContext context, bool isFromDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppTheme.primary,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isFromDate) {
          _fromDate = picked;
        } else {
          _toDate = picked;
        }
      });
      _fetchOrders(); // Recargamos automáticamente al cambiar la fecha
    }
  }

  void _clearDates() {
    setState(() {
      _fromDate = null;
      _toDate = null;
    });
    _fetchOrders();
  }

  Future<void> _fetchOrders() async {
    if (widget.customerId.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final list = await widget.api.getMyOrders(
        widget.customerId,
        searchField: 'orderId', // ✅ Búsqueda fija por ID
        searchTerm: _searchCtrl.text,
        fromDate: _fromDate?.toIso8601String(),
        toDate: _toDate?.toIso8601String(),
      );
      if (mounted) setState(() { _orders = list; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.customerId.isEmpty) {
      return const Center(child: Text("Identifícate para ver tus pedidos"));
    }

    final dateFormat = DateFormat('dd/MM/yyyy');

    return Column(
      children: [
        // ── BARRA DE BÚSQUEDA SIMPLIFICADA ──
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchCtrl,
            builder: (context, value, child) {
              return TextField(
                controller: _searchCtrl,
                onChanged: _onSearch,
                keyboardType: TextInputType.number, // ✅ Sugiere teclado numérico
                decoration: InputDecoration(
                  hintText: 'Buscar N° de Orden (Ej: 10248)',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: value.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            _fetchOrders();
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  // ✅ Bordes completamente redondeados
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.primary, width: 1.5),
                  ),
                ),
              );
            },
          ),
        ),

        // ── FILTROS DE FECHA ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _selectDate(context, true),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: _fromDate != null ? AppTheme.primary : Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                      color: _fromDate != null ? AppTheme.primary.withOpacity(0.05) : Colors.transparent,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.date_range, size: 16, color: _fromDate != null ? AppTheme.primary : Colors.grey),
                        const SizedBox(width: 6),
                        Text(
                          _fromDate != null ? dateFormat.format(_fromDate!) : "Desde",
                          style: TextStyle(
                            fontSize: 13, 
                            color: _fromDate != null ? AppTheme.primary : Colors.grey.shade700,
                            fontWeight: _fromDate != null ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: () => _selectDate(context, false),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: _toDate != null ? AppTheme.primary : Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                      color: _toDate != null ? AppTheme.primary.withOpacity(0.05) : Colors.transparent,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.date_range, size: 16, color: _toDate != null ? AppTheme.primary : Colors.grey),
                        const SizedBox(width: 6),
                        Text(
                          _toDate != null ? dateFormat.format(_toDate!) : "Hasta",
                          style: TextStyle(
                            fontSize: 13, 
                            color: _toDate != null ? AppTheme.primary : Colors.grey.shade700,
                            fontWeight: _toDate != null ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_fromDate != null || _toDate != null)
                IconButton(
                  icon: const Icon(Icons.filter_alt_off, color: Colors.redAccent, size: 20),
                  tooltip: 'Limpiar fechas',
                  onPressed: _clearDates,
                )
            ],
          ),
        ),

        // ── LISTA DE PEDIDOS ──
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _orders.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey),
                          SizedBox(height: 12),
                          Text("No se encontraron pedidos", style: TextStyle(color: Colors.grey, fontSize: 16)),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _fetchOrders,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(10),
                        itemCount: _orders.length,
                        itemBuilder: (ctx, i) {
                          final order = _orders[i];
                          final total = (order['totalAmount'] ?? 0).toDouble();
                          final dateStr = order['orderDate'] ?? '';
                          String formattedDate = dateStr;
                          try {
                            final date = DateTime.parse(dateStr);
                            formattedDate = DateFormat('dd/MM/yyyy HH:mm').format(date);
                          } catch (_) {}

                          return Card(
                            elevation: 2,
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.primary.withOpacity(0.1),
                                child: const Icon(Icons.receipt, color: AppTheme.primary),
                              ),
                              title: Text(
                                "Orden #${order['orderId']}",
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(formattedDate),
                                  Text("${order['shipCity']}, ${order['shipCountry']}"),
                                ],
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    "\$${total.toStringAsFixed(2)}",
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.green),
                                  ),
                                  const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
                                ],
                              ),
                              onTap: () => context.push('/invoice/${order['orderId']}'),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// CATÁLOGO DE PRODUCTOS
// -----------------------------------------------------------------------------
class _ProductCatalog extends StatefulWidget {
  final ApiService api;
  final Function(Product) onAdd;
  const _ProductCatalog({required this.api, required this.onAdd});
  @override
  State<_ProductCatalog> createState() => _ProductCatalogState();
}

class _ProductCatalogState extends State<_ProductCatalog> {
  List<Product> _products = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  
  // ✅ FIX: Almacenamos las imágenes decodificadas AQUÍ para que al hacer click 
  // en "AGREGAR" y recargar, no se congele toda la pantalla procesando Base64.
  // ✅ Asegúrate de que aquí también diga int
  Map<int, Uint8List?> _decodedImages = {};

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  void _loadProducts() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getProducts(_searchCtrl.text);
      
      // ✅ FIX: Cambiamos <String, Uint8List?> por <int, Uint8List?>
      final Map<int, Uint8List?> images = {}; 
      
      // Decodificamos una sola vez en 2do plano (o al cargar)
      for (var p in list) {
        images[p.id] = _decodeImage(p.profilePictureBase64); // Ya no dará error
      }

      if (mounted) {
        setState(() {
          _products = list;
          _decodedImages = images; // Guardamos el caché
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearch(String val) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _loadProducts);
  }

  Uint8List? _decodeImage(String? base64String) {
    if (base64String == null || base64String.isEmpty) return null;
    try {
      if (base64String.contains(',')) {
        base64String = base64String.split(',').last;
      }
      return base64Decode(base64String);
    } catch (e) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchCtrl,
            builder: (context, value, child) {
              return TextField(
                controller: _searchCtrl,
                onChanged: _onSearch,
                decoration: InputDecoration(
                  hintText: "Buscar...",
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: value.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            _loadProducts();
                          },
                        )
                      : null,
                  border: const OutlineInputBorder(),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : GridView.builder(
                  padding: const EdgeInsets.all(10),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.70,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: _products.length,
                  itemBuilder: (ctx, i) {
                    final p = _products[i];
                    // ✅ FIX: Usamos la imagen ya decodificada del caché
                    final imageBytes = _decodedImages[p.id]; 
                    final isOutOfStock = p.unitsInStock <= 0;

                    return Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(12),
                              ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  imageBytes != null
                                      ? Image.memory(
                                          imageBytes,
                                          fit: BoxFit.cover,
                                          errorBuilder: (ctx, err, stack) =>
                                              Container(
                                                color: Colors.grey.shade200,
                                                child: const Icon(
                                                  Icons.broken_image,
                                                  color: Colors.grey,
                                                ),
                                              ),
                                        )
                                      : Container(
                                          color: Colors.grey.shade200,
                                          child: const Icon(
                                            Icons.image,
                                            size: 50,
                                            color: Colors.grey,
                                          ),
                                        ),
                                  if (isOutOfStock) ...[
                                    Container(
                                      color: Colors.black.withOpacity(0.45),
                                    ),
                                    Center(
                                      child: Transform.rotate(
                                        angle: -0.4,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade700
                                                .withOpacity(0.9),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                              color: Colors.grey.shade400,
                                              width: 1.5,
                                            ),
                                          ),
                                          child: const Text(
                                            "AGOTADO",
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isOutOfStock ? Colors.grey : null,
                                  ),
                                ),
                                Text(
                                  "\$${p.unitPrice}",
                                  style: TextStyle(
                                    color: isOutOfStock
                                        ? Colors.grey
                                        : Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  "Stock: ${p.unitsInStock}",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isOutOfStock
                                        ? Colors.red.shade300
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: isOutOfStock
                                ? null
                                : () => widget.onAdd(p),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isOutOfStock
                                  ? Colors.grey.shade300
                                  : AppTheme.primary,
                              foregroundColor: Colors.white,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(
                                  bottom: Radius.circular(12),
                                ),
                              ),
                            ),
                            child: Text(isOutOfStock ? "AGOTADO" : "AGREGAR"),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// VISTA DEL CARRITO - REDISEÑADA
// -----------------------------------------------------------------------------
class _CartView extends StatelessWidget {
  final List<OrderDetail> cart;
  final Customer? client;
  final TextEditingController addressCtrl;
  final TextEditingController cityCtrl;
  final TextEditingController countryCtrl;
  final bool loading;
  final Function(int) onRemove;
  final VoidCallback onCheckout;
  final Function(int index, int newQty) onUpdateQuantity;

  const _CartView({
    required this.cart,
    required this.client,
    required this.addressCtrl,
    required this.cityCtrl,
    required this.countryCtrl,
    required this.loading,
    required this.onRemove,
    required this.onCheckout,
    required this.onUpdateQuantity,
  });

  Uint8List? _decodeClientImage(String? base64String) {
    if (base64String == null || base64String.isEmpty) return null;
    try {
      final clean = base64String.contains(',')
          ? base64String.split(',').last
          : base64String;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final clientImageBytes = _decodeClientImage(client?.profilePictureBase64);
    final double subtotal = cart.fold(0.0, (sum, item) => sum + item.subtotal);
    final double iva = subtotal * 0.15;
    final double total = subtotal + iva;
    final bool hasErrors = cart.any(
      (item) => item.quantity > item.maxStock || item.quantity <= 0,
    );

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.grey.shade100,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.blue.shade50,
                    backgroundImage: clientImageBytes != null
                        ? MemoryImage(clientImageBytes)
                        : null,
                    child: clientImageBytes == null
                        ? Icon(
                            Icons.person,
                            size: 32,
                            color: Colors.blue.shade300,
                          )
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Facturar a:",
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                        Text(
                          client?.name ?? "Cargando...",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (hasErrors)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.red.shade600,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      "Revisa las cantidades en rojo",
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (cart.isEmpty)
            const SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shopping_cart_outlined,
                      size: 64,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 12),
                    Text(
                      "Tu carrito está vacío",
                      style: TextStyle(color: Colors.grey, fontSize: 16),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, i) => _CartItemTile(
                  item: cart[i],
                  onRemove: () => onRemove(i),
                  onQuantityChanged: (val) => onUpdateQuantity(i, val),
                ),
                childCount: cart.length,
              ),
            ),
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.local_shipping_outlined,
                        color: AppTheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        "Dirección de Envío",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: addressCtrl,
                    decoration: InputDecoration(
                      hintText: "Dirección",
                      prefixIcon: const Icon(Icons.home_outlined, size: 20),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: cityCtrl,
                          decoration: InputDecoration(
                            hintText: "Ciudad",
                            prefixIcon: const Icon(
                              Icons.location_city,
                              size: 20,
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: Colors.grey.shade300,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: countryCtrl,
                          decoration: InputDecoration(
                            hintText: "País",
                            prefixIcon: const Icon(
                              Icons.flag_outlined,
                              size: 20,
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: Colors.grey.shade300,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _SummaryRow(
                    label: "Subtotal",
                    value: subtotal,
                    icon: Icons.receipt_outlined,
                  ),
                  const SizedBox(height: 6),
                  _SummaryRow(
                    label: "IVA (15%)",
                    value: iva,
                    icon: Icons.percent,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "TOTAL",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        "\$${total.toStringAsFixed(2)}",
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: (loading || hasErrors || cart.isEmpty)
                          ? null
                          : onCheckout,
                      icon: loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.payment, color: Colors.white),
                      label: Text(
                        loading ? "Procesando..." : "PAGAR AHORA",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: (hasErrors || cart.isEmpty)
                            ? Colors.grey.shade400
                            : AppTheme.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final double value;
  final IconData icon;
  const _SummaryRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
        const Spacer(),
        Text(
          "\$${value.toStringAsFixed(2)}",
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// CART ITEM TILE - CON DEBOUNCE Y FIX DEL CURSOR
// -----------------------------------------------------------------------------
class _CartItemTile extends StatefulWidget {
  final OrderDetail item;
  final VoidCallback onRemove;
  final Function(int) onQuantityChanged;

  const _CartItemTile({
    required this.item,
    required this.onRemove,
    required this.onQuantityChanged,
  });

  @override
  State<_CartItemTile> createState() => _CartItemTileState();
}

class _CartItemTileState extends State<_CartItemTile> {
  late TextEditingController _qtyCtrl;
  bool _error = false;
  Timer? _debounce; 

  @override
  void initState() {
    super.initState();
    _qtyCtrl = TextEditingController(text: widget.item.quantity.toString());
    _checkError(widget.item.quantity);
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _CartItemTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    final currentVal = int.tryParse(_qtyCtrl.text) ?? 0;
    if (widget.item.quantity != currentVal) {
      final newText = widget.item.quantity.toString();
      _qtyCtrl.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newText.length),
      );
      _checkError(widget.item.quantity);
    }
  }

  void _checkError(int val) {
    setState(() => _error = val > widget.item.maxStock || val < 1);
  }

  void _increment() {
    final current = int.tryParse(_qtyCtrl.text) ?? 0;
    final next = current + 1;
    _qtyCtrl.text = next.toString();
    _checkError(next);
    widget.onQuantityChanged(next);
  }

  void _decrement() {
    final current = int.tryParse(_qtyCtrl.text) ?? 0;
    if (current <= 1) return;
    final next = current - 1;
    _qtyCtrl.text = next.toString();
    _checkError(next);
    widget.onQuantityChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: _error
            ? Border.all(color: Colors.red.shade300, width: 1.5)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.inventory_2_outlined,
                color: AppTheme.primary,
                size: 26,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.item.productName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "\$${widget.item.unitPrice} c/u · Stock: ${widget.item.maxStock}",
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  if (_error)
                    Text(
                      widget.item.quantity < 1
                          ? "Mínimo 1 unidad"
                          : "Excede el stock disponible",
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _QtyButton(
                      icon: Icons.remove,
                      onTap: _decrement,
                      color: Colors.grey.shade700,
                    ),
                    SizedBox(
                      width: 48,
                      child: TextField(
                        controller: _qtyCtrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 6,
                            horizontal: 2,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: _error ? Colors.red : Colors.grey.shade300,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: _error ? Colors.red : AppTheme.primary,
                              width: 2,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: _error ? Colors.red : Colors.grey.shade300,
                            ),
                          ),
                        ),
                        style: TextStyle(
                          color: _error ? Colors.red : Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                        onChanged: (val) {
                          final newQty = int.tryParse(val) ?? 0;
                          _checkError(newQty); 
                          
                          if (_debounce?.isActive ?? false) _debounce!.cancel();
                          _debounce = Timer(const Duration(milliseconds: 500), () {
                            widget.onQuantityChanged(newQty);
                          });
                        },
                      ),
                    ),
                    _QtyButton(
                      icon: Icons.add,
                      onTap: _increment,
                      color: AppTheme.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "\$${widget.item.subtotal.toStringAsFixed(2)}",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: widget.onRemove,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(
                          Icons.delete_outline,
                          color: Colors.red.shade400,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  const _QtyButton({
    required this.icon,
    required this.onTap,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 16, color: color),
      ),
    );
  }
}