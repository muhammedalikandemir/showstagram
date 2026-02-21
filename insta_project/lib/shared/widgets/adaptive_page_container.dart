import 'package:flutter/material.dart';

import '../../core/utils/responsive.dart';

class AdaptivePageContainer extends StatelessWidget {
  const AdaptivePageContainer({super.key, required this.builder});

  final Widget Function(BuildContext context, double viewportWidth) builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = Responsive.contentMaxWidth(constraints.maxWidth);
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: builder(context, constraints.maxWidth),
          ),
        );
      },
    );
  }
}
