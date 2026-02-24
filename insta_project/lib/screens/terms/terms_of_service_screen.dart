import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/terms_provider.dart';

/// Uygulama ilk başlatıldığında gösterilen Kullanım Şartları ekranı.
/// Kullanıcı şartları kabul etmeden uygulamayı kullanamaz.
class TermsOfServiceScreen extends StatefulWidget {
  const TermsOfServiceScreen({super.key});

  @override
  State<TermsOfServiceScreen> createState() => _TermsOfServiceScreenState();
}

class _TermsOfServiceScreenState extends State<TermsOfServiceScreen>
    with TickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  bool _hasScrolledToBottom = false;
  bool _checkboxChecked = false;
  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_hasScrolledToBottom) {
      final max = _scrollController.position.maxScrollExtent;
      final current = _scrollController.offset;
      // İçeriğin %85'i görüntülendiğinde checkbox aktif olur
      if (current >= max * 0.85) {
        setState(() => _hasScrolledToBottom = true);
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _onAccept() async {
    await context.read<TermsProvider>().accept();
    // TermsProvider.accepted = true olduğunda App widget'ı AuthGate'i gösterir
  }

  Future<void> _onReject() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _RejectConfirmDialog(),
    );
    if (confirmed == true) {
      // Uygulamayı kapat
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Provider.of<ThemeProvider>(context);

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SafeArea(
          child: Column(
            children: [
              _Header(theme: theme),
              Expanded(
                child: _TermsContent(
                  scrollController: _scrollController,
                  theme: theme,
                ),
              ),
              _BottomPanel(
                theme: theme,
                hasScrolledToBottom: _hasScrolledToBottom,
                checkboxChecked: _checkboxChecked,
                onCheckboxChanged: (val) =>
                    setState(() => _checkboxChecked = val ?? false),
                onAccept: _checkboxChecked ? _onAccept : null,
                onReject: _onReject,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Header
// ─────────────────────────────────────────────
class _Header extends StatelessWidget {
  const _Header({required this.theme});
  final ThemeProvider theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: theme.primaryColor,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: theme.primaryColor.withValues(alpha: 0.15),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(Icons.camera_alt, color: theme.backgroundColor, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kullanım Şartları',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: theme.primaryColor,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  'Gizlilik ve Güvenlik Politikası',
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.secondaryColor,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: theme.surfaceColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.borderColor),
            ),
            child: Text(
              'v1.0',
              style: TextStyle(
                fontSize: 11,
                color: theme.secondaryColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Terms Content
// ─────────────────────────────────────────────
class _TermsContent extends StatelessWidget {
  const _TermsContent({
    required this.scrollController,
    required this.theme,
  });
  final ScrollController scrollController;
  final ThemeProvider theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.borderColor),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Scrollbar(
          controller: scrollController,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _section(
                  theme,
                  icon: Icons.info_outline,
                  title: '1. Genel Hükümler',
                  body:
                      'Bu uygulama ("Instagram Clone"), kullanıcıların fotoğraf ve video paylaşabileceği, '
                      'diğer kullanıcıları takip edebileceği ve sosyal etkileşimde bulunabileceği bir platformdur. '
                      'Uygulamayı kullanmak, bu Kullanım Şartlarını ve Gizlilik Politikasını okuduğunuzu, '
                      'anladığınızı ve kabul ettiğinizi gösterir. '
                      'Şartları kabul etmiyorsanız uygulamayı kullanmayınız.',
                ),
                _section(
                  theme,
                  icon: Icons.account_circle_outlined,
                  title: '2. Hesap Oluşturma ve Güvenlik',
                  body:
                      '• Kayıt sırasında doğru, güncel ve eksiksiz bilgi sağlamakla yükümlüsünüz.\n'
                      '• Hesabınızın güvenliğinden tamamen siz sorumlusunuz. Şifrenizi kimseyle paylaşmayınız.\n'
                      '• Tek bir kullanıcının birden fazla hesap oluşturması yasaktır.\n'
                      '• Hesabınıza yetkisiz erişim tespit ettiğinizde derhal destek birimiyle iletişime geçiniz.\n'
                      '• 18 yaşın altındaki bireyler uygulamayı kullanmadan önce ebeveyn ya da vasi onayı almalıdır.',
                ),
                _section(
                  theme,
                  icon: Icons.photo_library_outlined,
                  title: '3. İçerik Politikası',
                  body:
                      'Paylaşacağınız içeriklere ilişkin kurallar:\n\n'
                      '• Yüklediğiniz içeriklerin telif hakkı size ait olmalı ya da gerekli izinleri almış olmalısınız.\n'
                      '• Pornografik, müstehcen, şiddet içeren veya nefret söylemi barındıran içerik kesinlikle yasaktır.\n'
                      '• Kişisel verileri (TC Kimlik No, banka bilgisi vb.) paylaşmayınız.\n'
                      '• Taciz, zorbalık veya başka kullanıcıları tehdit eden içerik paylaşmayınız.\n'
                      '• Yanıltıcı, sahte veya dolandırıcılık amaçlı içerik yayınlamayınız.\n'
                      '• Platform, uygunsuz bulduğu içerikleri önceden bildirmeksizin kaldırma hakkını saklı tutar.',
                ),
                _section(
                  theme,
                  icon: Icons.shield_outlined,
                  title: '4. Gizlilik ve Kişisel Veri İşleme',
                  body:
                      'Kişisel verileriniz KVKK kapsamında korunmaktadır:\n\n'
                      '• Ad, e-posta adresi ve profil bilgileriniz hesabınızı yönetmek için toplanır ve işlenir.\n'
                      '• Yüklediğiniz medya dosyaları Firebase Storage\'da şifrelenmiş şekilde saklanır.\n'
                      '• Verileriniz üçüncü taraflarla yalnızca yasal zorunluluk ya da açık onayınız durumunda paylaşılır.\n'
                      '• Hesabınızı sildiğinizde kişisel verileriniz 30 gün içinde sistemden kalıcı olarak silinir.\n'
                      '• Çerez ve analitik veriler yalnızca uygulama deneyimini iyileştirmek amacıyla kullanılır.\n'
                      '• Verilerinize erişim, düzeltme ya da silme talebinde bulunmak için destek hattımızla iletişime geçebilirsiniz.',
                ),
                _section(
                  theme,
                  icon: Icons.gavel_outlined,
                  title: '5. Fikri Mülkiyet Hakları',
                  body:
                      '• Uygulama adı, logosu, tasarımı ve kaynak kodu telif hakkı kapsamında korunmaktadır.\n'
                      '• Uygulamayı tersine mühendislik yöntemiyle çözmeye çalışmak veya kopyalamak yasaktır.\n'
                      '• Paylaşılan içeriklerin telif hakları içeriği paylaşan kullanıcıya aittir; platform yalnızca hizmet sağlayıcı konumundadır.\n'
                      '• Kullanıcılar, içeriklerini paylaşarak platforma söz konusu içeriği görüntüleme ve işleme konusunda sınırlı bir lisans vermektedir.',
                ),
                _section(
                  theme,
                  icon: Icons.block_outlined,
                  title: '6. Yasaklı Davranışlar',
                  body:
                      'Aşağıdaki eylemler hesabınızın askıya alınmasına veya kalıcı olarak kapatılmasına yol açar:\n\n'
                      '• Botlar veya otomatik araçlarla işlem gerçekleştirmek.\n'
                      '• Spam içerik veya istenmeyen mesaj göndermek.\n'
                      '• Başkalarının hesabına yetkisiz erişim girişiminde bulunmak.\n'
                      '• Platformun güvenliğini tehdit eden yazılım çalıştırmak veya açık aramak.\n'
                      '• Sahte kimlik ya da başka bir kişiyi taklit etmek.',
                ),
                _section(
                  theme,
                  icon: Icons.update_outlined,
                  title: '7. Şartların Güncellenmesi',
                  body:
                      'Platform, bu Kullanım Şartlarını önceden bildirmeksizin güncelleme hakkını saklı tutar. '
                      'Önemli değişiklikler uygulamada bildirim olarak gösterilir. '
                      'Güncellenmiş şartlar yayınlandıktan sonra uygulamayı kullanmaya devam etmeniz, '
                      'yeni şartları kabul ettiğiniz anlamına gelir. '
                      'Şartlar güncellendiğinde, bu başlangıç ekranı yeniden gösterilecektir.',
                ),
                _section(
                  theme,
                  icon: Icons.contact_support_outlined,
                  title: '8. İletişim ve Destek',
                  body:
                      'Herhangi bir sorunuz, şikayetiniz veya veri işleme talepleriniz için:\n\n'
                      '• E-posta: destek@instagramclone.app\n'
                      '• Uygulama içi destek formu aracılığıyla bizimle iletişime geçebilirsiniz.\n'
                      '• Yanıt süresi iş günleri dahilinde en fazla 72 saattir.',
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.surfaceColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today_outlined,
                          color: theme.secondaryColor, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Son güncelleme: 24 Şubat 2026  •  Sürüm 1.0',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.secondaryColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(
    ThemeProvider theme, {
    required IconData icon,
    required String title,
    required String body,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: theme.primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: theme.primaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: TextStyle(
              fontSize: 13.5,
              color: theme.secondaryColor,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Bottom Panel (Checkbox + Buttons)
// ─────────────────────────────────────────────
class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.theme,
    required this.hasScrolledToBottom,
    required this.checkboxChecked,
    required this.onCheckboxChanged,
    required this.onAccept,
    required this.onReject,
  });

  final ThemeProvider theme;
  final bool hasScrolledToBottom;
  final bool checkboxChecked;
  final ValueChanged<bool?> onCheckboxChanged;
  final VoidCallback? onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final canCheck = hasScrolledToBottom;
    final canAccept = checkboxChecked;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        border: Border(top: BorderSide(color: theme.borderColor)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Scroll hint
          if (!hasScrolledToBottom)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.arrow_downward,
                      size: 14, color: theme.secondaryColor),
                  const SizedBox(width: 6),
                  Text(
                    'Kabul etmek için şartları aşağı kaydırın',
                    style: TextStyle(
                        fontSize: 12,
                        color: theme.secondaryColor,
                        fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),

          // Checkbox
          InkWell(
            onTap: canCheck
                ? () => onCheckboxChanged(!checkboxChecked)
                : null,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: checkboxChecked,
                      onChanged: canCheck ? onCheckboxChanged : null,
                      activeColor: theme.primaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: 13.5,
                          color: canCheck
                              ? theme.primaryColor
                              : theme.secondaryColor,
                          height: 1.4,
                        ),
                        children: [
                          const TextSpan(text: 'Kullanım Şartlarını ve '),
                          TextSpan(
                            text: 'Gizlilik Politikasını',
                            style: TextStyle(
                              color: theme.primaryColor,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.underline,
                              decorationColor: theme.primaryColor,
                            ),
                          ),
                          const TextSpan(text: ' okudum ve kabul ediyorum.'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onReject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.primaryColor,
                    side: BorderSide(color: theme.borderColor, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(
                    'Reddet',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: theme.primaryColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: canAccept
                        ? theme.primaryColor
                        : theme.primaryColor.withValues(alpha: 0.15),
                    boxShadow: canAccept
                        ? [
                            BoxShadow(
                              color: theme.primaryColor.withValues(alpha: 0.2),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: ElevatedButton(
                    onPressed: onAccept,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 18,
                          color: canAccept
                              ? theme.backgroundColor
                              : theme.secondaryColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Kabul Et ve Devam Et',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: canAccept
                                ? theme.backgroundColor
                                : theme.secondaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Reddet Onay Diyaloğu
// ─────────────────────────────────────────────
class _RejectConfirmDialog extends StatelessWidget {
  const _RejectConfirmDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.exit_to_app_outlined, size: 26),
          SizedBox(width: 10),
          Text(
            'Uygulamadan Çık',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      content: const Text(
        'Kullanım Şartlarını reddettiğinizde uygulama kapanacaktır. '
        'Uygulamayı tekrar açtığınızda şartlar yeniden gösterilecektir.\n\n'
        'Çıkmak istiyor musunuz?',
        style: TextStyle(fontSize: 14, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(
            'Geri Dön',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: const Text(
            'Uygulamayı Kapat',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
