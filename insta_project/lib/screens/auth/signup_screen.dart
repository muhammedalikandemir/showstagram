// ============================================================
// Güncelleyen: Bilal
// Tema Sistemi (Dark/Light Mode) Entegrasyonu
// ============================================================

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:insta_project/core/constants/input_limits.dart';
import 'package:insta_project/services/auth_service.dart';
import 'package:insta_project/providers/theme_provider.dart';
import 'package:insta_project/widgets/theme_toggle_button.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _authService = AuthService();
  
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _usernameController.dispose();
    _displayNameController.dispose();
    super.dispose();
  }

  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await _authService.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        username: _usernameController.text.trim().toLowerCase(),
        displayName: _displayNameController.text.trim(),
      );
      
      // Başarılı kayıt sonrası login sayfasına yönlendir
      if (mounted) {
        // Success message göster
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Hesap oluşturuldu. Doğrulama maili gönderildi.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
        
        // Login ekranına dön
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: const Color(0xFFD81B3A),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    
    return Scaffold(
      backgroundColor: themeProvider.backgroundColor,
      appBar: AppBar(
        backgroundColor: themeProvider.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeProvider.primaryColor, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 8),
            child: ThemeToggleButton(),
          ),
        ],
      ),
      body: Stack(
        children: [
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                  const SizedBox(height: 20),
                  
                  // Logo with animation
                  TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 800),
                    tween: Tween(begin: 0.0, end: 1.0),
                    builder: (context, value, child) {
                      return Transform.scale(
                        scale: value,
                        child: Opacity(
                          opacity: value,
                          child: Container(
                            width: 90,
                            height: 90,
                            decoration: BoxDecoration(
                              color: themeProvider.primaryColor,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: themeProvider.primaryColor.withValues(alpha: 0.3),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.person_add,
                              size: 45,
                              color: themeProvider.buttonTextColor,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  
                  // Title
                  Text(
                    'Hesap Oluştur',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: themeProvider.primaryColor,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Arkadaşlarınla fotoğraf paylaş',
                    style: TextStyle(
                      fontSize: 15,
                      color: themeProvider.secondaryColor,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 40),
                  
                  // Email Field
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(fontSize: 16, color: themeProvider.primaryColor),
                    decoration: InputDecoration(
                      labelText: 'Email',
                      labelStyle: TextStyle(color: themeProvider.secondaryColor, fontSize: 15),
                      hintText: 'example@email.com',
                      hintStyle: TextStyle(color: themeProvider.secondaryColor.withValues(alpha: 0.5)),
                      prefixIcon: Icon(Icons.email, color: themeProvider.iconColor, size: 22),
                      filled: true,
                      fillColor: themeProvider.textFieldColor,
                      border: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.borderColor, width: 1),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.focusBorderColor, width: 2),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.errorColor, width: 2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Email gerekli';
                      }
                      if (!value.contains('@')) {
                        return 'Geçerli bir email girin';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  
                  // Username Field
                  TextFormField(
                    controller: _usernameController,
                    maxLength: InputLimits.usernameMax,
                    style: TextStyle(fontSize: 16, color: themeProvider.primaryColor),
                    decoration: InputDecoration(
                      labelText: 'Kullanıcı Adı',
                      labelStyle: TextStyle(color: themeProvider.secondaryColor, fontSize: 15),
                      hintText: 'kullaniciadi',
                      hintStyle: TextStyle(color: themeProvider.secondaryColor.withValues(alpha: 0.5)),
                      prefixIcon: Icon(Icons.person, color: themeProvider.iconColor, size: 22),
                      filled: true,
                      fillColor: themeProvider.textFieldColor,
                      border: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.borderColor, width: 1),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.focusBorderColor, width: 2),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.errorColor, width: 2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Kullanıcı adı gerekli';
                      }
                      if (value.length < InputLimits.usernameMin) {
                        return 'Kullanıcı adı en az ${InputLimits.usernameMin} karakter olmalı';
                      }
                      if (value.length > InputLimits.usernameMax) {
                        return 'Kullanıcı adı en fazla ${InputLimits.usernameMax} karakter olabilir';
                      }
                      if (value.contains(' ')) {
                        return 'Kullanıcı adı boşluk içeremez';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  
                  // Display Name Field
                  TextFormField(
                    controller: _displayNameController,
                    maxLength: InputLimits.displayNameMax,
                    style: TextStyle(fontSize: 16, color: themeProvider.primaryColor),
                    decoration: InputDecoration(
                      labelText: 'Ad Soyad',
                      labelStyle: TextStyle(color: themeProvider.secondaryColor, fontSize: 15),
                      hintText: 'Ahmet Yılmaz',
                      hintStyle: TextStyle(color: themeProvider.secondaryColor.withValues(alpha: 0.5)),
                      prefixIcon: Icon(Icons.person_outline, color: themeProvider.iconColor, size: 22),
                      filled: true,
                      fillColor: themeProvider.textFieldColor,
                      border: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.borderColor, width: 1),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.focusBorderColor, width: 2),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.errorColor, width: 2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Ad soyad gerekli';
                      }
                      if (value.trim().length > InputLimits.displayNameMax) {
                        return 'Ad soyad en fazla ${InputLimits.displayNameMax} karakter olabilir';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  
                  // Password Field
                  TextFormField(
                    controller: _passwordController,
                    maxLength: InputLimits.passwordMax,
                    obscureText: _obscurePassword,
                    style: TextStyle(fontSize: 16, color: themeProvider.primaryColor),
                    decoration: InputDecoration(
                      labelText: 'Şifre',
                      labelStyle: TextStyle(color: themeProvider.secondaryColor, fontSize: 15),
                      hintText: 'En az 6 karakter',
                      hintStyle: TextStyle(color: themeProvider.secondaryColor.withValues(alpha: 0.5)),
                      prefixIcon: Icon(Icons.lock_outline, color: themeProvider.iconColor, size: 22),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: themeProvider.iconColor,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                      ),
                      filled: true,
                      fillColor: themeProvider.textFieldColor,
                      border: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.borderColor, width: 1),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.focusBorderColor, width: 2),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        borderSide: BorderSide(color: themeProvider.errorColor, width: 2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Şifre gerekli';
                      }
                      if (value.length < InputLimits.passwordMin) {
                        return 'Şifre en az ${InputLimits.passwordMin} karakter olmalı';
                      }
                      if (value.length > InputLimits.passwordMax) {
                        return 'Şifre en fazla ${InputLimits.passwordMax} karakter olabilir';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 28),
                  
                  // Signup Button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _signup,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: themeProvider.buttonColor,
                        foregroundColor: themeProvider.buttonTextColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
                        ),
                        elevation: 0,
                        shadowColor: themeProvider.primaryColor.withValues(alpha: 0.3),
                      ),
                      child: _isLoading
                          ? SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  themeProvider.buttonTextColor,
                                ),
                              ),
                            )
                          : const Text(
                              'Kayıt Ol',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  
                  // Terms Text
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'Kayıt olarak Kullanım Şartları ve Gizlilik\nPolitikasını kabul ediyorsunuz.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: themeProvider.secondaryColor,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  
                  // Login Link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Zaten hesabın var mı? ',
                        style: TextStyle(color: themeProvider.secondaryColor, fontSize: 15),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Text(
                          'Giriş Yap',
                          style: TextStyle(
                            color: themeProvider.primaryColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
        ],
      ),
    );
  }
}
