import 'package:flutter/material.dart';

class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.dmUnreadCount = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// DM okunmamış mesaj sayısı — Activity (veya DM) ikonu üzerinde rozet gösterir.
  final int dmUnreadCount;

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: onTap,
      items: [
        const BottomNavigationBarItem(
          icon: Icon(Icons.home_filled),
          label: 'Home',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.search),
          label: 'Search',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.movie_outlined),
          label: 'Reels',
        ),
        BottomNavigationBarItem(
          icon: Badge(
            isLabelVisible: dmUnreadCount > 0,
            label: Text(
              dmUnreadCount > 99 ? '99+' : '$dmUnreadCount',
              style: const TextStyle(fontSize: 10),
            ),
            child: const Icon(Icons.favorite_border),
          ),
          label: 'Activity',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          label: 'Profile',
        ),
      ],
    );
  }
}
