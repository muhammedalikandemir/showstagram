// ============================================================
// Güncelleyen: Bilal
// Tema Sistemi (Dark/Light Mode) Entegrasyonu
// ============================================================

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:insta_project/providers/theme_provider.dart';
import 'package:insta_project/widgets/theme_toggle_button.dart';
import 'package:insta_project/services/auth_service.dart';

/// Şifre sıfırlama ekranı
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _authService = AuthService();
  
  bool _isLoading = false;
  bool _emailSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendResetEmail() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await _authService.sendPasswordResetEmail(
        _emailController.text.trim(),
      );

      if (mounted) {
        setState(() {
          _emailSent = true;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: const Color(0xFFD81B3A),
          ),
        );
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
                child: _emailSent ? _buildSuccessView() : _buildFormView(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormView() {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    
    return Form(
      key: _formKey,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Lock Icon
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              color: themeProvider.primaryColor,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.lock_reset,
              size: 45,
              color: themeProvider.buttonTextColor,
            ),
          ),
          const SizedBox(height: 24),
          
          // Title
          Text(
            'Şifreni Sıfırla',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: themeProvider.primaryColor,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 12),
          
          // Description
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Email adresini gir, sana şifre sıfırlama\nbağlantısı gönderelim.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: themeProvider.secondaryColor,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 40),
          
          // Email Field
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            cursorColor: themeProvider.buttonColor,
            style: TextStyle(fontSize: 16, color: themeProvider.primaryColor),
            decoration: InputDecoration(
              labelText: 'Email',
              labelStyle: TextStyle(color: themeProvider.secondaryColor, fontSize: 15),
              hintText: 'example@email.com',
              hintStyle: TextStyle(color: themeProvider.secondaryColor.withValues(alpha: 0.5)),
              prefixIcon: Icon(Icons.email_outlined, color: themeProvider.iconColor, size: 22),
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
          const SizedBox(height: 28),
          
          // Send Button
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _sendResetEmail,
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
                shadowColor: themeProvider.primaryColor.withValues(alpha: 0.2),
              ).copyWith(
                elevation: WidgetStateProperty.all(0),
                shadowColor: WidgetStateProperty.all(themeProvider.primaryColor.withValues(alpha: 0.2)),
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
                      'Sıfırlama Bağlantısı Gönder',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 20),
          
          // Back to Login
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: themeProvider.primaryColor,
              overlayColor: themeProvider.buttonColor.withValues(alpha: 0.12),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Giriş ekranına dön',
              style: TextStyle(
                color: themeProvider.primaryColor,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessView() {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Success Icon
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: themeProvider.buttonColor,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.check_circle_outline,
            size: 60,
            color: themeProvider.buttonTextColor,
          ),
        ),
        const SizedBox(height: 28),
        
        // Success Title
        Text(
          'Email Gönderildi!',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w900,
            color: themeProvider.primaryColor,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 16),
        
        // Success Message
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            'Şifre sıfırlama talimatlarını içeren bir email gönderdik:',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: themeProvider.secondaryColor,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _emailController.text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: themeProvider.primaryColor,
          ),
        ),
        const SizedBox(height: 36),
        
        // Info Box
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: themeProvider.surfaceColor,
            borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(12),
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(20),
                        ),
            border: Border.all(color: themeProvider.borderColor),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: themeProvider.iconColor, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Emaili göremediysen spam klasörünü kontrol et.',
                  style: TextStyle(
                    color: themeProvider.secondaryColor,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 36),
        
        // Back to Login Button
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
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
            ),
            child: const Text(
              'Giriş Ekranına Dön',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        
        // Resend Link
        TextButton(
          onPressed: () {
            setState(() {
              _emailSent = false;
              _emailController.clear();
            });
          },
          child: Text(
            'Farklı email ile dene',
            style: TextStyle(
              color: themeProvider.primaryColor,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }
}
