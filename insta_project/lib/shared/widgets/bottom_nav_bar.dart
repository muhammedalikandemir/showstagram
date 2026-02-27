import 'package:flutter/material.dart';
import 'package:insta_project/l10n/app_strings.dart';

class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.activityUnreadCount = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Activity okunmamış bildirim sayısı.
  final int activityUnreadCount;

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: onTap,
      items: [
        BottomNavigationBarItem(
          icon: const Icon(Icons.home_filled),
          label: context.tr('home'),
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.search),
          label: context.tr('search'),
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.movie_outlined),
          label: 'Reels',
        ),
        BottomNavigationBarItem(
          icon: Badge(
            isLabelVisible: activityUnreadCount > 0,
            label: Text(
              activityUnreadCount > 99 ? '99+' : '$activityUnreadCount',
              style: const TextStyle(fontSize: 10),
            ),
            child: const Icon(Icons.favorite_border),
          ),
          label: context.tr('activity'),
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.person_outline),
          label: context.tr('profile'),
        ),
      ],
    );
  }
}
