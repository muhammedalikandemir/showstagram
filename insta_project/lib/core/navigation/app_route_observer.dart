import 'package:flutter/widgets.dart';

/// Sadece tam ekran [PageRoute] geçişlerini dinler.
/// Modal bottom sheet ve dialog gibi [ModalRoute] ama [PageRoute]
/// olmayan rotalar bu observer'ı tetiklemez; dolayısıyla yorumlar /
/// paylaşım gibi bottom sheet'ler video oynatımını durdurmaz.
final RouteObserver<PageRoute<dynamic>> appRouteObserver =
    RouteObserver<PageRoute<dynamic>>();
