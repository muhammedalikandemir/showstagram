import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../services/database_service.dart';

class InterestsOnboardingPage extends StatefulWidget {
  const InterestsOnboardingPage({super.key});

  @override
  State<InterestsOnboardingPage> createState() => _InterestsOnboardingPageState();
}

class _InterestsOnboardingPageState extends State<InterestsOnboardingPage> {
  static const List<String> _interestOptions = <String>[
    'muzik',
    'spor',
    'oyun',
    'teknoloji',
    'yazilim',
    'sinema',
    'fotografcilik',
    'seyahat',
    'moda',
    'yemek',
    'araba',
    'egitim',
  ];

  final Set<String> _selectedInterests = <String>{};
  final DatabaseService _databaseService = DatabaseService();
  final TextEditingController _customTagController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _customTagController.dispose();
    super.dispose();
  }

  void _addCustomInterest() {
    final raw = _customTagController.text.trim().toLowerCase();
    if (raw.isEmpty) return;
    final normalized = raw.startsWith('#') ? raw.substring(1) : raw;
    if (normalized.isEmpty) return;
    setState(() {
      _selectedInterests.add(normalized);
      _customTagController.clear();
    });
  }

  Future<void> _completeOnboarding() async {
    if (_saving) return;

    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return;

    setState(() => _saving = true);
    try {
      await _databaseService.completeUserOnboarding(
        userId: uid,
        interests: _selectedInterests.toList(),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('İlgi Alanlarını Seç'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sana daha iyi içerik göstermek için ilgi alanlarını seç.',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                'En az 1 tane seçebilirsin. Sonradan değiştirilebilir.',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customTagController,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addCustomInterest(),
                      decoration: const InputDecoration(
                        prefixText: '#',
                        hintText: 'Kendi etiketini yaz',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: _addCustomInterest,
                    icon: const Icon(Icons.add),
                    label: const Text('Ekle'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _interestOptions.map((interest) {
                      final selected = _selectedInterests.contains(interest);
                      return FilterChip(
                        label: Text('#$interest'),
                        selected: selected,
                        onSelected: (value) {
                          setState(() {
                            if (value) {
                              _selectedInterests.add(interest);
                            } else {
                              _selectedInterests.remove(interest);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _saving ? null : _completeOnboarding,
                  icon: const Icon(Icons.auto_awesome),
                  label: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          'Kişiselleştirilmiş Feede Geç',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
