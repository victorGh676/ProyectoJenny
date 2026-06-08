import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/api_service.dart';
import '../../config/theme.dart';
import 'package:intl/intl.dart';

class CustomerRegisterScreen extends StatefulWidget {
  const CustomerRegisterScreen({super.key});

  @override
  State<CustomerRegisterScreen> createState() => _CRS();
}

class _CRS extends State<CustomerRegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _idController = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _cedula = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _birthDateCtrl = TextEditingController();
  DateTime? _selectedDate;

  bool _loading = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  File? _selectedImage;
  String? _base64Image;
  final Map<String, String> _serverErrors = {};
  final _api = ApiService();

  String? _getServerError(String key) {
    final foundKey = _serverErrors.keys.firstWhere(
      (k) => k.toLowerCase() == key.toLowerCase(),
      orElse: () => "",
    );
    return foundKey.isNotEmpty ? _serverErrors[foundKey] : null;
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final XFile? photo = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
    );
    _processImage(photo);
  }

  void _processImage(XFile? photo) async {
    if (photo == null) return;
    final bytes = await File(photo.path).readAsBytes();
    setState(() {
      _selectedImage = File(photo.path);
      _base64Image = base64Encode(bytes);
    });
  }

  Future<void> _selectDate() async {
    // Máximo: ayer (no puede seleccionar hoy ni fechas futuras)
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2000),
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

  Future<void> _registerAndLogin() async {
    setState(() => _serverErrors.clear());
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    String? finalPhone;
    if (_phone.text.isNotEmpty) {
      String raw = _phone.text.trim();
      if (raw.startsWith('0')) raw = raw.substring(1);
      finalPhone = "593$raw";
    }

    final regRes = await _api.registerCustomerPublic(
      customerId: _idController.text.trim().toUpperCase(),
      name: _name.text.trim(),
      email: _email.text.trim(),
      password: _password.text,
      cedula: _cedula.text.trim(),
      profilePictureBase64: _base64Image,
      address: _address.text.trim().isEmpty ? null : _address.text.trim(),
      phone: finalPhone,
      birthDate: _selectedDate,
    );

    if (!regRes['success']) {
      setState(() => _loading = false);
      if (regRes['errors'] != null) {
        final errorsData = regRes['errors'];
        if (errorsData is Map) {
          errorsData.forEach(
            (k, v) => _serverErrors[k.toString()] = v.toString(),
          );
        }
        _formKey.currentState!.validate();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Revisa los errores en rojo"),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(regRes['message']),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
      return;
    }

    final loginRes = await _api.loginCustomerPublic(
      _email.text.trim(),
      _password.text,
    );

    if (mounted) {
      setState(() => _loading = false);
      if (loginRes['success']) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', loginRes['token']);
        if (loginRes['customerId'] != null)
          await prefs.setString('customerId', loginRes['customerId']);
        if (loginRes['name'] != null)
          await prefs.setString('fullName', loginRes['name']);
        await prefs.setString('userType', 'customer');
        await prefs.setString('email', _email.text.trim());
        context.go('/customer');
      } else {
        context.pop();
      }
    }
  }

  // ── Formatter: solo mayúsculas, un espacio entre palabras, máx 30 ──
  static final _nameFormatter = _UpperSingleSpaceFormatter();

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
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Crear cuenta',
          style: TextStyle(
            color: Color(0xFF1A202C),
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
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
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "NorthWind",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1A202C),
                            ),
                          ),
                          const Text(
                            "Crea tu cuenta",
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
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFF7FAFC),
                          border: Border.all(
                            color: const Color(0xFFCBD5E0),
                            width: 1.5,
                          ),
                          image: _selectedImage != null
                              ? DecorationImage(
                                  image: FileImage(_selectedImage!),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: _selectedImage == null
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  Icon(Icons.camera_alt_outlined,
                                      size: 24,
                                      color: Color(0xFF718096)),
                                  SizedBox(height: 2),
                                  Text(
                                    "Foto",
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF718096),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── ID ──
                  _label("ID"),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _idController,
                    maxLength: 5,
                    textCapitalization: TextCapitalization.characters,
                    style: _inputStyle,
                    decoration: _inputDec(
                      hint: "ABC12",
                      icon: Icons.tag_rounded,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[A-Z0-9]')),
                    ],
                    validator: (v) =>
                        v!.length != 5 ? 'Debe tener exactamente 5 caracteres' : null,
                  ),
                  const SizedBox(height: 14),

                  // ── Cédula ──
                  _label("Cédula"),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _cedula,
                    keyboardType: TextInputType.number,
                    maxLength: 10,
                    style: _inputStyle,
                    decoration: _inputDec(
                      hint: "1234567890",
                      icon: Icons.badge_outlined,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    validator: (v) {
                      if (v!.isEmpty) return 'Requerido';
                      if (v.length != 10) return 'Debe tener 10 dígitos';
                      return _getServerError('Cedula');
                    },
                  ),
                  const SizedBox(height: 14),

                  // ── Nombre ──
                  _label("Nombre completo"),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _name,
                    maxLength: 30,
                    style: _inputStyle,
                    decoration: _inputDec(
                      hint: "JUAN PÉREZ",
                      icon: Icons.person_outline_rounded,
                    ),
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(30),
                      _nameFormatter,
                    ],
                    validator: (v) {
                      if (v!.isEmpty) return 'Requerido';
                      if (v.trim().length < 3) return 'Nombre muy corto';
                      return _getServerError('Name');
                    },
                  ),
                  const SizedBox(height: 14),

                  // ── Email ──
                  _label("Correo electrónico"),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    style: _inputStyle,
                    decoration: _inputDec(
                      hint: "ejemplo@gmail.com",
                      icon: Icons.mail_outline_rounded,
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Requerido';
                      if (v.length < 5) return 'Mínimo 5 caracteres';
                      if (v.length > 254) return 'Máximo 254 caracteres';
                      final regex = RegExp(r"^[^\s@]+@[^\s@]+\.[^\s@]+$");
                      if (!regex.hasMatch(v)) return 'Formato inválido';
                      if (v.startsWith('.') || v.endsWith('.'))
                        return 'Formato inválido';
                      if (v.indexOf('@') != v.lastIndexOf('@'))
                        return 'Solo puede contener un @';
                      return _getServerError('Email');
                    },
                  ),
                  const SizedBox(height: 14),

                  // ── Celular ──
                  _label("Celular"),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    style: _inputStyle,
                    decoration: _inputDec(
                      hint: "0991234567",
                      icon: Icons.phone_outlined,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    validator: (v) {
                      if (v!.isNotEmpty && v.length < 9) return 'Número inválido';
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
                      icon: Icons.calendar_today_outlined,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // ── Dirección ──
                  _label("Dirección"),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _address,
                    style: _inputStyle,
                    decoration: _inputDec(
                      hint: "Opcional",
                      icon: Icons.map_outlined,
                    ),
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

                  // ── Contraseña ──
                  _label("Contraseña"),
                  const SizedBox(height: 4),
                  const Text(
                    "Mayúscula, minúscula, número y símbolo · 6–16 caracteres",
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF718096),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _password,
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
                        onPressed: () =>
                            setState(() => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Requerido';
                      if (v.length < 6) return 'Mínimo 6 caracteres';
                      if (v.length > 16) return 'Máximo 16 caracteres';
                      if (!v.contains(RegExp(r'[A-Z]')))
                        return 'Falta una letra mayúscula';
                      if (!v.contains(RegExp(r'[a-z]')))
                        return 'Falta una letra minúscula';
                      if (!v.contains(RegExp(r'[0-9]')))
                        return 'Falta un número';
                      if (!v.contains(RegExp(r'[!@#\$%^&*(),.?":{}|<>]')))
                        return 'Falta un símbolo especial';
                      return _getServerError('Password');
                    },
                  ),
                  const SizedBox(height: 14),

                  // ── Confirmar ──
                  _label("Confirmar contraseña"),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _confirmPassword,
                    obscureText: _obscureConfirm,
                    style: _inputStyle,
                    decoration: _inputDec(
                      hint: "••••••••",
                      icon: Icons.lock_outline_rounded,
                      suffix: IconButton(
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                          color: const Color(0xFFA0AEC0),
                        ),
                        onPressed: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                    ),
                    validator: (v) =>
                        v != _password.text ? 'Las contraseñas no coinciden' : null,
                  ),
                  const SizedBox(height: 28),

                  // ── Botón principal ──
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
                      onPressed: _loading ? null : _registerAndLogin,
                      icon: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.person_add_rounded, size: 20),
                      label: Text(
                        _loading ? "Creando cuenta..." : "Crear cuenta",
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // ── Volver ──
                  Center(
                    child: TextButton.icon(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded,
                          size: 13),
                      label: const Text("Volver al inicio de sesión"),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF718096),
                        textStyle: const TextStyle(fontSize: 13),
                      ),
                      onPressed: () => context.pop(),
                    ),
                  ),
                ],
              ),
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
  }) =>
      InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
            color: Color(0xFFBEC8D2), fontSize: 14),
        prefixIcon: Icon(icon, size: 20, color: const Color(0xFF718096)),
        suffixIcon: suffix,
        counterText: "",
        filled: true,
        fillColor: const Color(0xFFF7FAFC),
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
    _idController.dispose();
    _name.dispose();
    _email.dispose();
    _cedula.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _address.dispose();
    _phone.dispose();
    _birthDateCtrl.dispose();
    super.dispose();
  }
}

// ── Formatter: convierte a mayúsculas y bloquea doble espacio ──
class _UpperSingleSpaceFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Solo letras, tildes, ñ y un espacio entre palabras
    String text = newValue.text.toUpperCase();
    // Eliminar caracteres no permitidos (números, símbolos)
    text = text.replaceAll(RegExp(r'[^A-ZÁÉÍÓÚÑ\s]'), '');
    // Evitar doble espacio y no empezar con espacio
    text = text.replaceAll(RegExp(r'  +'), ' ');
    if (text.startsWith(' ')) text = text.trimLeft();

    return newValue.copyWith(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}