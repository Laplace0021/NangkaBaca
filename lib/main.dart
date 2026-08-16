import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

import 'features/auth/screens/role_wrapper.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/main/screens/app_shell.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NangkaBaca Digital',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: ThemeData(
        fontFamily: 'Poppins',
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFAF9F6),
      ),
      home: const RoleWrapper(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Tahan tampilan loading netral krem selama Firebase mengecek token login lokal
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFFFAF9F6),
            body: Center(
              child: CircularProgressIndicator(
                color: Color(0xFF44ACFF),
              ),
            ),
          );
        }

        // Jika user sudah terautentikasi -> Langsung ke AppShell
        if (snapshot.hasData && snapshot.data != null) {
          return const AppShell();
        }

        // Jika belum ada user -> Ke LoginScreen
        return const LoginScreen();
      },
    );
  }
}