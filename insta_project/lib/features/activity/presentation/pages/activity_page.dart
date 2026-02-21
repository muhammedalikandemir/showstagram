import 'package:flutter/material.dart';

class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Text('Activity', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          SizedBox(height: 16),
          ListTile(leading: CircleAvatar(), title: Text('alex liked your post')), 
          ListTile(leading: CircleAvatar(), title: Text('sude started following you')),
          ListTile(leading: CircleAvatar(), title: Text('mert mentioned you in a comment')),
        ],
      ),
    );
  }
}
