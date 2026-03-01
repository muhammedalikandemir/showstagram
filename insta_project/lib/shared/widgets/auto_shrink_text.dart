// ============================================================
// Bilal Tarafından Yazıldı
// AutoShrinkText — Taşma durumunda otomatik küçülen metin
// ============================================================

import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';

/// Alan dolunca fontu [minFontSize]'e kadar küçülten Text widget'ı.
/// Minimum boyuta ulaşınca ellipsis gösterir.
///
/// ```dart
/// Flexible(child: AutoShrinkText(username, style: textTheme.titleMedium))
/// ```
class AutoShrinkText extends StatelessWidget {
  const AutoShrinkText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines = 1,
    this.minFontSize = 9.0,
  });

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int maxLines;
  final double minFontSize;

  @override
  Widget build(BuildContext context) {
    return AutoSizeText(
      text,
      style: style,
      maxLines: maxLines,
      minFontSize: minFontSize,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
    );
  }}