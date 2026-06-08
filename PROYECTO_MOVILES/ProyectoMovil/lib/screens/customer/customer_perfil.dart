import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/api_service.dart';
import '../../config/theme.dart';
import 'package:intl/intl.dart';

class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({super.key});

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _api = ApiService();

  final _idCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _cedulaCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _birthDateCtrl = TextEditingController();
  DateTime? _selectedDate;

  bool _loading = false;
  bool _obscurePassword = true;

  File? _newImageFile;
  String? _newBase64Image;
  Uint8List? _currentImageBytes;

  Map<String, String> _serverErrors = {};

  static final _nameFormatter = _UpperSingleSpaceFormatter();

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    setState(() => _loading = true);
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('customerId');

    if (id != null && id.isNotEmpty) {
      _idCtrl.text = id;
      try {
        final customer = await _api.getCustomerById(id);
        if (customer != null) {
          setState(() {
            _nameCtrl.text = customer.name;
            _emailCtrl.text = customer.email;
            _cedulaCtrl.text = customer.cedula ?? "";
            _addressCtrl.text = customer.address ?? "";

            String rawPhone = customer.phone ?? "";
            if (rawPhone.startsWith("593")) {
              rawPhone = "0${rawPhone.substring(3)}";
            }
            _phoneCtrl.text = rawPhone;

            if (customer.birthDate != null) {
              _selectedDate = customer.birthDate;
              _birthDateCtrl.text =
                  DateFormat('dd/MM/yyyy').format(customer.birthDate!);
            }

            if (customer.profilePictureBase64 != null &&
                customer.profilePictureBase64!.isNotEmpty) {
              try {
                String clean = customer.profilePictureBase64!.contains(',')
                    ? customer.profilePictureBase64!.split(',')[1]
                    : customer.profilePictureBase64!;
                _currentImageBytes = base64Decode(clean);
              } catch (_) {}
            }
          });
        }
      } catch (_) {}
    }
    setState(() => _loading = false);
  }

  Future<void> _selectDate() async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final initial = (_selectedDate != null && _selectedDate!.isBefore(DateTime.now()))
        ? _selectedDate!
        : DateTime(2000);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: yesterday,
      locale: const Locale('es', 'ES'),
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _birthDateCtrl.text = DateFormat('dd/MM/yyyy').format(picked);
      });
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final XFile? photo = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 70,
    );
    if (photo != null) {
      final bytes = await File(photo.path).readAsBytes();
      setState(() {
        _newImageFile = File(photo.path);
        _newBase64Image = base64Encode(bytes);
      });
    }
  }

  void _clearError(String field) {
    if (_serverErrors.containsKey(field)) {
      setState(() => _serverErrors.remove(field));
    }
  }

  Future<void> _saveChanges() async {
    setState(() => _serverErrors.clear());
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    String? finalPhone;
    if (_phoneCtrl.text.isNotEmpty) {
      String raw = _phoneCtrl.text.trim();
      if (raw.startsWith('0')) raw = raw.substring(1);
      finalPhone = "593$raw";
    }

    final res = await _api.updateCustomer(
      id: _idCtrl.text,
      name: _nameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      cedula: _cedulaCtrl.text.trim(),
      profilePictureBase64: _newBase64Image,
      password: _passwordCtrl.text.isNotEmpty ? _passwordCtrl.text : null,
      address: _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
      phone: finalPhone,
      birthDate: _selectedDate,
    );

    setState(() => _loading = false);

    if (res['success']) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('fullName', _nameCtrl.text.trim());
      await prefs.setString('email', _emailCtrl.text.trim());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Perfil actualizado con éxito"),
            backgroundColor: Colors.green,
          ),
        );
        _newImageFile = null;
        _newBase64Image = null;
        _passwordCtrl.clear();
        _loadUserData();
      }
    } else {
      if (res['errors'] != null) {
        setState(() {
          _serverErrors = Map<String, String>.from(res['errors']);
        });
        _formKey.currentState!.validate();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message'] ?? "Error desconocido"),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF4F6F9),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 18, color: Color(0xFF4A5568)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Mi perfil',
          style: TextStyle(
            color: Color(0xFF1A202C),
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: _loading && _nameCtrl.text.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Header ──
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.store_mall_directory_rounded,
                              size: 20,
                              color: AppTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "NorthWind",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1A202C),
                                ),
                              ),
                              Text(
                                "Edita tu información",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF718096),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // ── Foto ──
                      Center(
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              Container(
                                width: 84,
                                height: 84,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFFF7FAFC),
                                  border: Border.all(
                                    color: const Color(0xFFCBD5E0),
                                    width: 1.5,
                                  ),
                                  image: _newImageFile != null
                                      ? DecorationImage(
                                          image: FileImage(_newImageFile!),
                                          fit: BoxFit.cover,
                                        )
                                      : _currentImageBytes != null
                                          ? DecorationImage(
                                              image: MemoryImage(
                                                  _currentImageBytes!),
                                              fit: BoxFit.cover,
                                            )
                                          : null,
                                ),
                                child: (_newImageFile == null &&
                                        _currentImageBytes == null)
                                    ? Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: const [
                                          Icon(Icons.person_outline_rounded,
                                              size: 28,
                                              color: Color(0xFF718096)),
                                        ],
                                      )
                                    : null,
                              ),
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: AppTheme.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Colors.white, width: 2),
                                ),
                                child: const Icon(Icons.camera_alt_rounded,
                                    size: 13, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // ── ID (solo lectura) ──
                      _label("ID"),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _idCtrl,
                        readOnly: true,
                        style: _inputStyle.copyWith(
                            color: const Color(0xFF718096)),
                        decoration: _inputDec(
                          hint: "",
                          icon: Icons.tag_rounded,
                          filled: true,
                          fillColor: const Color(0xFFF1F5F9),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // ── Nombre ──
                      _label("Nombre completo"),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _nameCtrl,
                        maxLength: 30,
                        style: _inputStyle,
                        decoration: _inputDec(
                            hint: "JUAN PÉREZ",
                            icon: Icons.person_outline_rounded),
                        onChanged: (_) => _clearError("Name"),
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(30),
                          _nameFormatter,
                        ],
                        validator: (v) {
                          if (v!.isEmpty) return 'Requerido';
                          if (v.trim().length < 3) return 'Muy corto';
                          if (_serverErrors.containsKey("Name"))
                            return _serverErrors["Name"];
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // ── Cédula ──
                      _label("Cédula"),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _cedulaCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 10,
                        style: _inputStyle,
                        decoration: _inputDec(
                            hint: "1234567890",
                            icon: Icons.badge_outlined),
                        onChanged: (_) => _clearError("Cedula"),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(10),
                        ],
                        validator: (v) {
                          if (v!.length != 10) return 'Debe tener 10 dígitos';
                          if (_serverErrors.containsKey("Cedula"))
                            return _serverErrors["Cedula"];
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // ── Email ──
                      _label("Correo electrónico"),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        style: _inputStyle,
                        decoration: _inputDec(
                            hint: "ejemplo@gmail.com",
                            icon: Icons.mail_outline_rounded),
                        onChanged: (_) => _clearError("Email"),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Requerido';
                          if (v.length < 5) return 'Mínimo 5 caracteres';
                          if (v.length > 254) return 'Máximo 254 caracteres';
                          final regex =
                              RegExp(r"^[^\s@]+@[^\s@]+\.[^\s@]+$");
                          if (!regex.hasMatch(v)) return 'Formato inválido';
                          if (v.startsWith('.') || v.endsWith('.'))
                            return 'Formato inválido';
                          if (v.indexOf('@') != v.lastIndexOf('@'))
                            return 'Solo puede contener un @';
                          if (_serverErrors.containsKey("Email"))
                            return _serverErrors["Email"];
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // ── Celular ──
                      _label("Celular"),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        maxLength: 10,
                        style: _inputStyle,
                        decoration: _inputDec(
                            hint: "0991234567",
                            icon: Icons.phone_outlined),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(10),
                        ],
                        validator: (v) {
                          if (v!.isNotEmpty && v.length < 9)
                            return 'Número inválido';
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // ── Fecha de nacimiento ──
                      _label("Fecha de nacimiento"),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _birthDateCtrl,
                        readOnly: true,
                        onTap: _selectDate,
                        style: _inputStyle,
                        decoration: _inputDec(
                            hint: "dd/mm/aaaa",
                            icon: Icons.calendar_today_outlined),
                      ),
                      const SizedBox(height: 14),

                      // ── Dirección ──
                      _label("Dirección"),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _addressCtrl,
                        style: _inputStyle,
                        decoration: _inputDec(
                            hint: "Opcional", icon: Icons.map_outlined),
                      ),
                      const SizedBox(height: 22),

                      // ── Divider Seguridad ──
                      Row(
                        children: [
                          Expanded(
                              child: Divider(color: Colors.grey.shade200)),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              "Seguridad",
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF718096),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                              child: Divider(color: Colors.grey.shade200)),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // ── Contraseña (opcional) ──
                      _label("Nueva contraseña"),
                      const SizedBox(height: 4),
                      const Text(
                        "Mayúscula, minúscula, número y símbolo · 6–16 caracteres · Dejar vacío para no cambiar",
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF718096),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        style: _inputStyle,
                        decoration: _inputDec(
                          hint: "••••••••",
                          icon: Icons.lock_outline_rounded,
                          suffix: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                              color: const Color(0xFFA0AEC0),
                            ),
                            onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return null;
                          if (v.length < 6) return 'Mínimo 6 caracteres';
                          if (v.length > 16) return 'Máximo 16 caracteres';
                          if (!v.contains(RegExp(r'[A-Z]')))
                            return 'Falta una letra mayúscula';
                          if (!v.contains(RegExp(r'[a-z]')))
                            return 'Falta una letra minúscula';
                          if (!v.contains(RegExp(r'[0-9]')))
                            return 'Falta un número';
                          if (!v.contains(
                              RegExp(r'[!@#\$%^&*(),.?":{}|<>]')))
                            return 'Falta un símbolo especial';
                          if (_serverErrors.containsKey("Password"))
                            return _serverErrors["Password"];
                          return null;
                        },
                      ),
                      const SizedBox(height: 28),

                      // ── Botón guardar ──
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _loading ? null : _saveChanges,
                          icon: _loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_rounded, size: 20),
                          label: Text(
                            _loading ? "Guardando..." : "Guardar cambios",
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  static const TextStyle _inputStyle = TextStyle(
    fontSize: 15,
    color: Color(0xFF1A202C),
    fontWeight: FontWeight.w500,
  );

  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFF2D3748),
        ),
      );

  InputDecoration _inputDec({
    required String hint,
    required IconData icon,
    Widget? suffix,
    bool filled = true,
    Color fillColor = const Color(0xFFF7FAFC),
  }) =>
      InputDecoration(
        hintText: hint,
        hintStyle:
            const TextStyle(color: Color(0xFFBEC8D2), fontSize: 14),
        prefixIcon: Icon(icon, size: 20, color: const Color(0xFF718096)),
        suffixIcon: suffix,
        counterText: "",
        filled: filled,
        fillColor: fillColor,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppTheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppTheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppTheme.error, width: 1.5),
        ),
      );

  @override
  void dispose() {
    _idCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _cedulaCtrl.dispose();
    _passwordCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _birthDateCtrl.dispose();
    super.dispose();
  }
}

// ── Formatter: mayúsculas, sin doble espacio, sin números ni símbolos ──
class _UpperSingleSpaceFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    String text = newValue.text.toUpperCase();
    text = text.replaceAll(RegExp(r'[^A-ZÁÉÍÓÚÑ\s]'), '');
    text = text.replaceAll(RegExp(r'  +'), ' ');
    if (text.startsWith(' ')) text = text.trimLeft();

    return newValue.copyWith(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}