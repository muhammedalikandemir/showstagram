import 'package:flutter/material.dart';
// import 'package:firebase_core/firebase_core.dart'; // Firebase geçici kapalı
// import 'firebase_options.dart';
import 'app.dart';

void main() async {
  // Firebase başlatma geçici olarak kapalı (hızlı test için)
  // WidgetsFlutterBinding.ensureInitialized();
  // await Firebase.initializeApp(
  //   options: DefaultFirebaseOptions.currentPlatform,
  // );
  runApp(const App());
}
