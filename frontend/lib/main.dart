import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import './providers/auth_provider.dart';
import './providers/house_provider.dart';
import './providers/chat_provider.dart';
import './providers/wallet_provider.dart';
import './providers/ai_chat_provider.dart';
import './utils/app_theme.dart';

import './screens/login_screen.dart';
import './screens/home_screen.dart';

// === IMPORTS SALAKTA ===
import './screens/salakta_explorer_screen.dart';
import './screens/salakta_cuisine_screen.dart';
import './screens/salakta_histoire_screen.dart';
import './screens/salakta_plage_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => HouseProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()..init()),
        ChangeNotifierProvider(create: (_) => AiChatProvider()),
      ],
      child: MaterialApp(
        title: 'Salakta Beach Vibes',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.dark,
        darkTheme: BeachVibes.darkTheme,
        theme: BeachVibes.darkTheme,

        // Démarrage selon isAuthenticated
        home: Consumer<AuthProvider>(
          builder: (ctx, auth, _) {
            return auth.isAuthenticated
                ? const HomeScreen()
                : const LoginScreen();
          },
        ),

        routes: {
          '/home': (ctx) => const HomeScreen(),
          '/login': (ctx) => const LoginScreen(),

          // === ROUTES SALAKTA ===
          '/salakta-explorer': (ctx) => const SalaktaExplorerScreen(),
          '/salakta-cuisine': (ctx) => const SalaktaCuisineScreen(),
          '/salakta-histoire': (ctx) => const SalaktaHistoireScreen(),
          '/salakta-plage': (ctx) => const SalaktaPlageScreen(),
        },
      ),
    );
  }
}
