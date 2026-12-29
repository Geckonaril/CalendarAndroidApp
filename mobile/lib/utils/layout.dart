import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Ekran boyutuna göre yerleşim kararları.
extension ScreenLayout on BuildContext {
  /// Liste ve formların okunur en büyük genişliği.
  static const _maxContentWidth = 680.0;

  /// Tablet, katlanabilir ve yatay telefon: görünüm düğmeleri altta
  /// değil yanda durur; böylece takvime ayrılan yükseklik azalmaz.
  bool get usesSideRail {
    final size = MediaQuery.sizeOf(this);
    return size.width >= 600 || size.width > size.height;
  }

  /// Yatay telefon gibi yüksekliği az ekranlar.
  bool get isShort => MediaQuery.sizeOf(this).height < 480;

  /// Sayfa içeriğinin kenar boşluğu. Geniş ekranda içerik ortalanır,
  /// kaydırma alanı ise ekranın tamamını kaplamaya devam eder.
  EdgeInsets pagePadding({double top = 0, double bottom = 24}) {
    final width = MediaQuery.sizeOf(this).width;
    final system = MediaQuery.paddingOf(this);
    final side = math.max(16.0, (width - _maxContentWidth) / 2);

    return EdgeInsets.fromLTRB(
      math.max(side, system.left + 16),
      top,
      math.max(side, system.right + 16),
      system.bottom + bottom,
    );
  }
}
