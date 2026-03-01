import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../../services/database_service.dart';

class OnboardingInterestsPage extends StatefulWidget {
  const OnboardingInterestsPage({super.key});

  @override
  State<OnboardingInterestsPage> createState() =>
      _OnboardingInterestsPageState();
}

class _OnboardingInterestsPageState extends State<OnboardingInterestsPage> {
  static const Color _silver = Color(0xFFE3E8F2);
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

  final DatabaseService _databaseService = DatabaseService();
  final TextEditingController _customTagController = TextEditingController();
  final Set<String> _selectedInterests = <String>{};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _customTagController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final user = await _databaseService.getUser(uid);
      if (!mounted) return;
      _selectedInterests
        ..clear()
        ..addAll(user?.onboardingInterests ?? const <String>[]);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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

  Future<void> _save() async {
    if (_saving) return;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return;

    setState(() => _saving = true);
    try {
      await _databaseService.completeUserOnboarding(
        userId: uid,
        interests: _selectedInterests.toList(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İlgi alanları güncellendi')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: const Color(0xFFD81B3A)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('İlgi Alanları')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Feed önerilerini iyileştirmek için etiketlerini düzenle.',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customTagController,
                      textInputAction: TextInputAction.done,
                      cursorColor: isDark ? _silver : null,
                      onSubmitted: (_) => _addCustomInterest(),
                      decoration: InputDecoration(
                        prefixText: '#',
                        hintText: 'Özel etiket ekle',
                        border: const OutlineInputBorder(),
                        enabledBorder: isDark
                            ? const OutlineInputBorder(
                                borderSide: BorderSide(color: _silver),
                              )
                            : null,
                        focusedBorder: isDark
                            ? const OutlineInputBorder(
                                borderSide: BorderSide(color: _silver, width: 1.6),
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    style: isDark
                        ? FilledButton.styleFrom(
                            backgroundColor: _silver,
                            foregroundColor: Colors.black,
                          )
                        : null,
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
                    children: {
                      ..._interestOptions,
                      ..._selectedInterests,
                    }.map((interest) {
                      final selected = _selectedInterests.contains(interest);
                      return FilterChip(
                        label: Text('#$interest'),
                        selected: selected,
                        selectedColor: isDark ? _silver : null,
                        checkmarkColor: isDark ? Colors.black : null,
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
                child: FilledButton(
                  style: isDark
                      ? FilledButton.styleFrom(
                          backgroundColor: _silver,
                          foregroundColor: Colors.black,
                        )
                      : null,
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Kaydet'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
