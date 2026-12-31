import 'package:flutter/material.dart';

import '../../widgets/liquid_glass_dialog.dart';

import '../../data/app_state.dart';
import '../../data/health_consent.dart';
import '../../router.dart';
import '../../widgets/allergy_fields.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/liquid_glass_chip_surface.dart';
import '../../widgets/liquid_glass_surface.dart';

/// Shown right after sign-up, before the setup wizard: asks about food
/// allergies (F21) and collects KVKK explicit consent (F20). The wizard
/// cannot be reached without ticking the consent box.
class HealthConsentScreen extends StatefulWidget {
  const HealthConsentScreen({super.key, this.initialAllergies});

  /// Answers entered on sign-up, kept in memory until consent is given.
  final AllergyProfile? initialAllergies;

  @override
  State<HealthConsentScreen> createState() => _HealthConsentScreenState();
}

class _HealthConsentScreenState extends State<HealthConsentScreen> {
  late final Set<Allergen> _selected = {
    ...(widget.initialAllergies ?? AppState.instance.allergies).allergens,
  };
  late final _otherController = TextEditingController(
    text: (widget.initialAllergies ?? AppState.instance.allergies).otherNote,
  );
  bool _consentGiven = false;
  bool _saving = false;
  bool _editingAllergies = false;

  @override
  void dispose() {
    _otherController.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    setState(() => _saving = true);
    await AppState.instance.saveHealthConsent(
      allergies: AllergyProfile(
        allergens: _selected,
        otherNote: _otherController.text,
      ),
      now: DateTime.now(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(context).pushNamed(AppRoutes.setupGender);
  }

  void _showPrivacyNotice() {
    showLiquidGlassBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Aydınlatma metni',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                kPrivacyNotice,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppBackButton(),
                    const SizedBox(height: 24),
                    Text(
                      'Alerjen içeren yiyecekleri ayırt edebilmen için '
                      'yanıtlarını sağlık onayından sonra kaydedeceğiz.',
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 24),
                    if (widget.initialAllergies != null &&
                        !_editingAllergies) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Alerji yanıtların',
                              style: textTheme.titleMedium,
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                setState(() => _editingAllergies = true),
                            child: const Text('Düzenle'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (_selected.isEmpty &&
                              _otherController.text.trim().isEmpty)
                            const LiquidGlassChipSurface(
                              child: Chip(label: Text('Alerjim yok')),
                            ),
                          for (final allergen in Allergen.values)
                            if (_selected.contains(allergen))
                              LiquidGlassChipSurface(
                                child: Chip(label: Text(allergen.label)),
                              ),
                          if (_otherController.text.trim().isNotEmpty)
                            LiquidGlassChipSurface(
                              child: Chip(
                                label: Text(
                                  'Diğer: ${_otherController.text.trim()}',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ] else
                      AllergyFields(
                        selected: _selected,
                        otherController: _otherController,
                        onChanged: (next) => setState(() {
                          _selected
                            ..clear()
                            ..addAll(next);
                        }),
                      ),
                    const SizedBox(height: 16),
                    _ConsentCard(
                      consentGiven: _consentGiven,
                      onChanged: (value) =>
                          setState(() => _consentGiven = value),
                      onOpenNotice: _showPrivacyNotice,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _consentGiven && !_saving ? _continue : null,
                  child: const Text('Devam'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsentCard extends StatelessWidget {
  const _ConsentCard({
    required this.consentGiven,
    required this.onChanged,
    required this.onOpenNotice,
  });

  final bool consentGiven;
  final ValueChanged<bool> onChanged;
  final VoidCallback onOpenNotice;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    // A Material (not a decorated Container) so the CheckboxListTile's ink
    // splash is painted on the card instead of hidden behind it.
    return LiquidGlassSurface(
      borderRadius: 16,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.shield_rounded, size: 20, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('KVKK onayı', style: textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Kilo, beslenme ve alerji bilgilerin sağlık verisi sayılır. '
              'Devam etmek için aydınlatma metnini okuyup açık rıza vermen '
              'gerekiyor.',
              style: textTheme.bodyMedium,
            ),
            TextButton(
              onPressed: onOpenNotice,
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: const Text('Aydınlatma metnini oku'),
            ),
            CheckboxListTile(
              value: consentGiven,
              onChanged: (value) => onChanged(value ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(kConsentCheckboxText, style: textTheme.bodyMedium),
            ),
          ],
        ),
      ),
    );
  }
}
