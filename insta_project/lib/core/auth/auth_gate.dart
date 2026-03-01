import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../app.dart';
import '../../models/user_model.dart';
import '../../services/database_service.dart';
import '../../features/onboarding/presentation/pages/interests_onboarding_page.dart';
import '../../screens/auth/email_verification_screen.dart';
import '../../screens/auth/login_screen.dart';

/// Kullanıcı oturum durumunu kontrol eden wrapper widget
/// Firebase Auth state'e göre uygun ekranı gösterir
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  static final DatabaseService _databaseService = DatabaseService();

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
                    color: const Color(0xFFD81B3A),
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
          final uid = snapshot.data!.uid;
          return StreamBuilder<UserModel?>(
            stream: _databaseService.getUserStream(uid),
            builder: (context, userSnapshot) {
              if (userSnapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              final user = userSnapshot.data;
              final mustVerifyEmail = user?.requiresEmailVerification ?? false;
              final isEmailVerified = snapshot.data!.emailVerified;
              if (mustVerifyEmail && !isEmailVerified) {
                return const EmailVerificationScreen();
              }
              final onboardingCompleted = user?.onboardingCompletedAt != null;
              if (!onboardingCompleted) {
                return const InterestsOnboardingPage();
              }
              return const MainShell();
            },
          );
        } else {
          // Kullanıcı giriş yapmamış - Login ekranına yönlendir
          return const LoginScreen();
        }
      },
    );
  }
}
