import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:proyectomovil/models/customer.dart';
import 'package:proyectomovil/models/product.dart';
import 'package:proyectomovil/models/orderdetail.dart';
import '../config/theme.dart'; // Asegúrate de que esta ruta sea correcta para tu ApiConfig

class ApiService {
  /// Obtiene los headers con el token si existe
  Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    return {
      "Content-Type": "application/json",
      "accept": "application/json", 
      if (token != null) "Authorization": "Bearer $token",
    };
  }

  // ===========================================================================
  // 🔐 AUTENTICACIÓN Y REGISTRO (EXCLUSIVO CLIENTES)
  // ===========================================================================

  Future<Map<String, dynamic>> loginCustomerPublic(
    String email,
    String password,
  ) async {
    try {
      print('🔐 Intentando login de cliente en: ${ApiConfig.baseUrl}/api/customers/login');

      final res = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/api/customers/login'),
            headers: {
              "Content-Type": "application/json",
              "accept": "application/json",
            },
            body: jsonEncode({"email": email, "password": password}),
          )
          .timeout(const Duration(seconds: 10));

      print('Status Code: ${res.statusCode}');
      final data = jsonDecode(res.body);

      if (res.statusCode == 200) {
        return {
          'success': true,
          'token': data['token'],
          'customerId': data['customerId'],
          'name': data['name'],
          'message': 'Bienvenido',
        };
      }

      return {
        'success': false,
        'message': data['detail'] ?? 'Credenciales inválidas o acceso denegado',
      };
    } catch (e) {
      print('Error login: $e');
      return {'success': false, 'message': 'Error de conexión: $e'};
    }
  }

  Future<Map<String, dynamic>> registerCustomerPublic({
    required String customerId,
    required String name,
    required String email,
    required String password,
    required String cedula,
    String? profilePictureBase64,
    String? address,
    String? phone,
    DateTime? birthDate,
  }) async {
    try {
      final body = {
        "id": customerId,
        "name": name,
        "email": email,
        "cedula": cedula,
        "password": password,
        "currentBalance": 0,
        "profilePictureBase64": profilePictureBase64,
        "address": address,
        "phone": phone,
        "birthDate": birthDate?.toIso8601String(),
      };

      final res = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/api/customers/register'),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return {'success': true, 'message': 'Cliente registrado exitosamente'};
      }

      // Manejo de errores
      try {
        final errorJson = jsonDecode(res.body);

        if (errorJson['errors'] is List) {
          Map<String, String> standardizedErrors = {};
          for (var err in errorJson['errors']) {
            if (err['propertyName'] != null && err['errorMessage'] != null) {
              standardizedErrors[err['propertyName']] = err['errorMessage'];
            }
          }
          return {
            'success': false,
            'message': 'Por favor corrige los errores.',
            'errors': standardizedErrors,
          };
        }

        if (errorJson['errors'] is Map) {
          return {
            'success': false,
            'message': 'Error de validación',
            'errors': errorJson['errors'],
          };
        }

        return {
          'success': false,
          'message': errorJson['detail'] ?? errorJson['title'] ?? 'Error en el registro',
        };
      } catch (_) {
        return {'success': false, 'message': 'Error del servidor: ${res.statusCode}'};
      }
    } catch (e) {
      return {'success': false, 'message': 'Error de conexión: $e'};
    }
  }

  // ===========================================================================
  // 📦 CATÁLOGO DE PRODUCTOS (SOLO LECTURA)
  // ===========================================================================

  Future<List<Product>> getProducts(String search) async {
    try {
      final headers = await _headers();

      final queryParams = {
        'PageNumber': '1',
        'PageSize': '50',
        'OrderDescending': 'false',
        'SearchField': 'name',
      };

      if (search.isNotEmpty) {
        queryParams['SearchTerm'] = search;
      }

      final uri = Uri.parse('${ApiConfig.baseUrl}/api/products')
          .replace(queryParameters: queryParams);

      var res = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 403 || res.statusCode == 401) {
        return _getMockProducts();
      }

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final items = data['items'] as List? ?? [];
        return items.map((e) => Product.fromJson(e)).toList();
      }

      return [];
    } catch (e) {
      return _getMockProducts();
    }
  }

  List<Product> _getMockProducts() {
    return [
      Product(id: 1, name: "Chai (Demo)", unitPrice: 18.0, unitsInStock: 39),
      Product(id: 2, name: "Chang (Demo)", unitPrice: 19.0, unitsInStock: 17),
      Product(id: 3, name: "Aniseed Syrup (Demo)", unitPrice: 10.0, unitsInStock: 13),
      Product(id: 4, name: "Chef Anton's Cajun", unitPrice: 22.0, unitsInStock: 53),
    ];
  }

  // ===========================================================================
  // 🛒 PEDIDOS Y FACTURACIÓN
  // ===========================================================================

  Future<int> createOrder(
    String customerId,
    List<OrderDetail> details,
    String address,
    String city,
    String country,
  ) async {
    final headers = await _headers();
    final payload = {
      "customerId": customerId,
      "shipAddress": address,
      "shipCity": city,
      "shipCountry": country,
      "shipPostalCode": "170101",
      "orderDetails": details.map((d) => d.toJson()).toList(),
    };

    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/CreateOrder'),
      headers: headers,
      body: jsonEncode(payload),
    );

    if (res.statusCode >= 200 && res.statusCode < 300) {
      try {
        return jsonDecode(res.body)['id'];
      } catch (_) {
        return 0; 
      }
    }
    throw Exception("Error creando orden (${res.statusCode}): ${res.body}");
  }

  Future<List<dynamic>> getMyOrders(
  String customerId, {
  String searchField = '',
  String searchTerm = '',
  String? fromDate,
  String? toDate,
}) async {
  try {
    final headers = await _headers();
    
    // Explicitamos el tipo Map<String, String> para que Uri.replace lo acepte sin problemas
    final params = <String, String>{
      'PageNumber': '1',
      'PageSize': '50',
      'CustomerId': customerId,
      'OrderDescending': 'true',
      'SearchField': searchField,
    };
    
    if (searchTerm.isNotEmpty) params['SearchTerm'] = searchTerm;
    
    // Agregamos las fechas si el usuario las seleccionó en la interfaz
    if (fromDate != null) params['FromDate'] = fromDate;
    if (toDate != null) params['ToDate'] = toDate;

    final uri = Uri.parse('${ApiConfig.baseUrl}/api/orders')
        .replace(queryParameters: params);

    final res = await http.get(uri, headers: headers);

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      return data['items'] as List<dynamic>;
    }
    return [];
  } catch (e) {
    return [];
  }
}
  Future<Map<String, dynamic>> getOrderFullDetails(int id) async {
    final headers = await _headers();
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/GetOrderById/$id'),
      headers: headers,
    );

    if (res.statusCode == 200) {
      return jsonDecode(res.body);
    }
    throw Exception("No se pudo cargar el detalle de la orden");
  }

  // ===========================================================================
  // 👤 PERFIL DEL CLIENTE
  // ===========================================================================

  Future<List<Customer>> getCustomers(String query) async {
    try {
      final res = await getCustomersPaginated(
        page: 1,
        pageSize: 50,
        searchTerm: query,
      );
      return (res['items'] as List).map((e) => e as Customer).toList();
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, dynamic>> getCustomersPaginated({
    required int page,
    required int pageSize,
    String searchTerm = '',
  }) async {
    final headers = await _headers();
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/customers').replace(
      queryParameters: {
        'PageNumber': page.toString(),
        'PageSize': pageSize.toString(),
        'OrderDescending': 'false',
        if (searchTerm.isNotEmpty) 'SearchTerm': searchTerm,
      },
    );
    final res = await http.get(uri, headers: headers);
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      return {
        'items': (data['customers'] as List).map((e) => Customer.fromJson(e)).toList(),
        'totalRecords': data['totalRecords'] ?? 0,
      };
    }
    throw Exception("Error cargando clientes");
  }

  Future<Customer?> getCustomerById(String id) async {
    final headers = await _headers();
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/GetCustomerById/$id'),
      headers: headers,
    );
    if (res.statusCode == 200) return Customer.fromJson(jsonDecode(res.body));
    return null;
  }

  Future<Map<String, dynamic>> updateCustomer({
    required String id,
    required String name,
    required String cedula,
    required String email,
    String? profilePictureBase64,
    String? password,
    String? address,
    String? phone,
    DateTime? birthDate,
  }) async {
    try {
      final headers = await _headers();
      final body = {
        "id": id,
        "name": name,
        "cedula": cedula,
        "email": email,
        "currentBalance": 0,
        "profilePictureBase64": profilePictureBase64,
        "password": password,
        "address": address,
        "phone": phone,
        "birthDate": birthDate?.toIso8601String(),
      };

      final res = await http
          .put(
            Uri.parse('${ApiConfig.baseUrl}/UpdateCustomer/$id'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return {'success': true, 'message': 'Perfil actualizado correctamente'};
      }

      try {
        final errorJson = jsonDecode(res.body);
        if (errorJson['errors'] is List) {
          Map<String, String> standardizedErrors = {};
          for (var err in errorJson['errors']) {
            if (err['propertyName'] != null && err['errorMessage'] != null) {
              standardizedErrors[err['propertyName']] = err['errorMessage'];
            }
          }
          return {
            'success': false,
            'message': 'Error de validación',
            'errors': standardizedErrors, 
          };
        }
        return {'success': false, 'message': errorJson['detail'] ?? 'Error al actualizar'};
      } catch (_) {
        return {'success': false, 'message': 'Error del servidor: ${res.statusCode}'};
      }
    } catch (e) {
      return {'success': false, 'message': 'Error de conexión: $e'};
    }
  }

  Future<String?> createPaymentIntent(double amount) async {
  try {
    final headers = await _headers();
    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/create-payment-intent'),
      headers: headers,
      body: jsonEncode({"amount": amount}),
    ).timeout(const Duration(seconds: 10));

    if (res.statusCode == 200) {
      return jsonDecode(res.body)['clientSecret'];
    }
    return null;
  } catch (e) {
    print('createPaymentIntent error: $e');
    return null;
  }
}
}