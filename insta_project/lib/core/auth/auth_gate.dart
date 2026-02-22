import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../app.dart';
import '../../screens/auth/login_screen.dart';

/// Kullanıcı oturum durumunu kontrol eden wrapper widget
/// Firebase Auth state'e göre uygun ekranı gösterir
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Bağlantı bekleniyor
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // Hata durumu
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 80,
                    color: Colors.red,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Bir hata oluştu',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    snapshot.error.toString(),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        }

        // Kullanıcı durumuna göre ekran göster
        if (snapshot.hasData && snapshot.data != null) {
          // Kullanıcı giriş yapmış - Ana uygulamaya yönlendir
          return const MainShell();
        } else {
          // Kullanıcı giriş yapmamış - Login ekranına yönlendir
          return const LoginScreen();
        }
      },
    );
  }
}
