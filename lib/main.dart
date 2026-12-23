import 'package:flutter/foundation.dart';
import 'package:expense_trace/models/transaction.dart';
import 'package:expense_trace/models/transaction_type.dart';
import 'package:expense_trace/models/payment_type.dart';
import 'package:expense_trace/services/auth_service.dart';
import 'package:expense_trace/utilities/app_theme.dart';
import 'package:expense_trace/utilities/theme_provider.dart';
import 'package:expense_trace/utilities/transaction_provider.dart';
import 'package:expense_trace/view/splash_screen.dart';
import 'package:expense_trace/services/firebase_options.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:expense_trace/view/login_screen.dart';
import 'package:expense_trace/view/main_navigation_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:logger/logger.dart';

final logger = Logger();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Hive.initFlutter();

    Hive.registerAdapter(TransactionAdapter());
    Hive.registerAdapter(TransactionTypeAdapter());
    Hive.registerAdapter(PaymentTypeAdapter());

    await Hive.openBox<Transaction>('transactions');
    await Hive.openBox(AuthService.authBoxName);

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (context) => TransactionProvider(),
            lazy: false,
          ),
          ChangeNotifierProvider(create: (context) => ThemeProvider()),
        ],
        child: const MyApp(),
      ),
    );
  } catch (e) {
    logger.e("Critical initialization error: $e");
    // Run minimal app to show error if necessary
    runApp(MaterialApp(
        home: Scaffold(body: Center(child: Text("Startup Error: $e")))));
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Expense Trace',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeProvider.themeMode,
          home: const AuthWrapper(),
        );
      },
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final _authService = AuthService();
  bool _isInitializing = true;
  bool _isAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _checkInitialAuth();
  }

  Future<void> _checkInitialAuth() async {
    await _authService.clearLegacyDemoSession();

    // 1. Check if user already has an active session (Guest or Firebase)
    bool hasSession = _authService.isSessionActive;

    // 2. If not immediately active, try background silent login for Google
    if (!hasSession && !kIsWeb) {
      final silentUser = await _authService.trySilentLogin();
      if (silentUser != null) {
        hasSession = true;
      }
    }

    // 3. Check again if Firebase Auth settled with a currentUser
    if (FirebaseAuth.instance.currentUser != null) {
      hasSession = true;
    }

    // Delay to let splash screen animation complete smoothly
    await Future.delayed(const Duration(milliseconds: 1800));

    if (mounted) {
      setState(() {
        _isAuthenticated = hasSession;
        _isInitializing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitializing) {
      return const SplashScreen();
    }

    if (_isAuthenticated) {
      return const MainNavigationScreen();
    }

    return StreamBuilder<User?>(
      initialData: FirebaseAuth.instance.currentUser,
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SplashScreen();
        }

        if ((snapshot.hasData && snapshot.data != null) ||
            _authService.isSessionActive) {
          return const MainNavigationScreen();
        }

        return const LoginScreen();
      },
    );
  }
}
