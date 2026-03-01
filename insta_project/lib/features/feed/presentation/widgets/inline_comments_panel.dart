import 'package:flutter/material.dart';

import 'comments_bottom_sheet.dart';

/// Instagram tarzı inline yorum paneli.
///
/// Video veya post içeriğinin üzerine katman olarak yerleştirilir.
/// Panel her zaman ekranın altında sabit durur; klavye açıldığında
/// yalnızca composer (yazma alanı) klavyenin hemen üstüne kayar.
/// Bunun için kullanıldığı [Scaffold]'un `resizeToAvoidBottomInset: false`
/// olması gerekir.
class InlineCommentsPanel extends StatefulWidget {
  const InlineCommentsPanel({
    super.key,
    required this.postId,
    required this.currentUserId,
    required this.initialCount,
    required this.onClose,
    this.onCountChanged,
    this.heightFactor = 0.72,
  });

  final String postId;
  final String currentUserId;
  final int initialCount;

  /// Panel kapatılmak istediğinde çağrılır.
  final VoidCallback onClose;
  final ValueChanged<int>? onCountChanged;

  /// Ekran yüksekliğinin kaçı kadar panel açılacak (0.0 – 1.0).
  final double heightFactor;

  @override
  State<InlineCommentsPanel> createState() => _InlineCommentsPanelState();
}

class _InlineCommentsPanelState extends State<InlineCommentsPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<Offset> _slideAnim;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

    _fadeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0, 0.5, curve: Curves.easeIn),
      ),
    );

    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (!_ctrl.isAnimating) {
      await _ctrl.reverse();
    }
    if (mounted) widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    // Panel yüksekliği sabittir; klavye paneli kaydırmaz.
    final panelHeight =
        (screenHeight * widget.heightFactor).clamp(240.0, screenHeight);

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Stack(
          children: [
            // --- Backdrop -------------------------------------------
            Positioned.fill(
              child: FadeTransition(
                opacity: _fadeAnim,
                child: GestureDetector(
                  onTap: _dismiss,
                  behavior: HitTestBehavior.opaque,
                  child: Container(color: Colors.black54),
                ),
              ),
            ),

            // --- Yorum paneli ---------------------------------------
            // bottom: 0 → panel her zaman ekranın altında sabit durur.
            // Klavye açıldığında panel KAYMAZ; CommentsBottomSheet içindeki
            // composer kendi MediaQuery.viewInsetsOf(context).bottom
            // padding'ini okuyarak yalnızca yazma alanını klavye üstüne taşır.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SlideTransition(
                position: _slideAnim,
                child: GestureDetector(
                  onTap: () {},
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    height: panelHeight,
                    child: CommentsBottomSheet(
                      postId: widget.postId,
                      currentUserId: widget.currentUserId,
                      initialCount: widget.initialCount,
                      onCountChanged: widget.onCountChanged,
                      onRequestClose: _dismiss,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
