import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:proyectomovil/config/theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/customer_register_screen.dart';
import 'screens/customer/customer_home.dart';
import 'screens/customer/customer_perfil.dart';
import 'screens/customer/invoice_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Stripe
  Stripe.publishableKey = 'pk_test_51TdX7c2QYuaJbvVgQNjHqHgwyWdnh8SQ19jAGFW5kMx6XMoeDwf1JHX9Ox1BmU2az3FDsFsdfQgnBsF3l7Sq0rFX00HILAmwj2';
  // ← QUITAR el await Stripe.instance.applySettings()

  // SSL desarrollo
  HttpOverrides.global = MyHttpOverrides();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'NorthWind',
      theme: AppTheme.theme,
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en', 'US'),
        Locale('es', 'ES'),
      ],
    );
  }
}

final _router = GoRouter(
  initialLocation: '/login',
  routes: [
    GoRoute(path: '/login',             builder: (_, __) => const LoginScreen()),
    GoRoute(path: '/customer-register', builder: (_, __) => const CustomerRegisterScreen()),
    GoRoute(path: '/customer',          builder: (_, __) => const CustomerHomeScreen()),
    GoRoute(path: '/customer-profile',  builder: (_, __) => const CustomerProfileScreen()),
    GoRoute(
      path: '/invoice/:id',
      builder: (_, state) {
        final orderId = int.parse(state.pathParameters['id']!);
        return InvoiceScreen(orderId: orderId);
      },
    ),
  ],
);

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (c, h, p) => true;
  }
}