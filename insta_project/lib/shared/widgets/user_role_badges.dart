import 'package:flutter/material.dart';

import '../../models/user_model.dart';

class UserRoleBadges extends StatelessWidget {
  final UserModel? user;
  final bool? isVerified;
  final bool? isAdmin;
  final bool? isDeveloper;
  final double iconSize;
  final double spacing;

  const UserRoleBadges({
    super.key,
    this.user,
    this.isVerified,
    this.isAdmin,
    this.isDeveloper,
    this.iconSize = 14,
    this.spacing = 4,
  });

  @override
  Widget build(BuildContext context) {
    final bool effectiveVerified = isVerified ?? user?.isVerified ?? false;
    final bool effectiveAdmin = isAdmin ?? user?.isAdmin ?? false;
    final bool effectiveDeveloper = isDeveloper ?? user?.isDeveloper ?? false;

    if (!effectiveVerified && !effectiveAdmin && !effectiveDeveloper) {
      return const SizedBox.shrink();
    }

    final List<Widget> badges = [];

    if (effectiveVerified) {
      badges.add(
        Tooltip(
          message: 'Doğrulanmış hesap',
          child: Icon(
            Icons.verified,
            size: iconSize,
            color: Colors.blue,
          ),
        ),
      );
    }

    if (effectiveAdmin || effectiveDeveloper) {
      final bool showDeveloper = effectiveDeveloper;

      badges.add(
        Tooltip(
          message: showDeveloper ? 'Developer' : 'Admin',
          child: Icon(
            Icons.admin_panel_settings,
            size: iconSize,
            color: showDeveloper ? Colors.orange : const Color(0xFFD81B3A),
          ),
        ),
      );
    }

    return Wrap(
      spacing: spacing,
      children: badges,
    );
  }
}