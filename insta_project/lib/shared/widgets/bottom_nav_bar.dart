import 'package:flutter/cupertino.dart';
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
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.55),
            width: 0.8,
          ),
        ),
      ),
      child: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: onTap,
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.home_outlined),
            activeIcon: const Icon(Icons.home_filled),
            label: context.tr('home'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.search_outlined),
            activeIcon: const Icon(Icons.search),
            label: context.tr('search'),
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.smart_display_outlined),
            activeIcon: Icon(Icons.smart_display_rounded),
            label: 'Reels',
          ),
          BottomNavigationBarItem(
            icon: Badge(
              isLabelVisible: activityUnreadCount > 0,
              label: Text(
                activityUnreadCount > 99 ? '99+' : '$activityUnreadCount',
                style: const TextStyle(fontSize: 10),
              ),
              child: const Icon(CupertinoIcons.heart),
            ),
            activeIcon: Badge(
              isLabelVisible: activityUnreadCount > 0,
              label: Text(
                activityUnreadCount > 99 ? '99+' : '$activityUnreadCount',
                style: const TextStyle(fontSize: 10),
              ),
              child: const Icon(CupertinoIcons.heart_fill),
            ),
            label: context.tr('activity'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.person_outline),
            activeIcon: const Icon(Icons.person),
            label: context.tr('profile'),
          ),
        ],
      ),
    );
  }
}
