import 'package:flutter/material.dart';

import '../data/health_consent.dart';
import 'liquid_glass_chip_surface.dart';
import 'liquid_glass_surface.dart';

/// Allergy answers shared by sign-up and the consent step. The caller owns
/// the answers; this widget never persists health data on its own.
class AllergyFields extends StatelessWidget {
  const AllergyFields({
    super.key,
    required this.selected,
    required this.otherController,
    required this.onChanged,
  });

  final Set<Allergen> selected;
  final TextEditingController otherController;
  final ValueChanged<Set<Allergen>> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Alerjin var mı?',
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text('Birden fazla seçebilirsin.', style: textTheme.bodyMedium),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            LiquidGlassChipSurface(
              selected: selected.isEmpty && otherController.text.trim().isEmpty,
              child: FilterChip(
                label: const Text('Alerjim yok'),
                selected:
                    selected.isEmpty && otherController.text.trim().isEmpty,
                onSelected: (_) {
                  otherController.clear();
                  onChanged({});
                },
              ),
            ),
            for (final allergen in Allergen.values)
              LiquidGlassChipSurface(
                selected: selected.contains(allergen),
                child: FilterChip(
                  label: Text(allergen.label),
                  selected: selected.contains(allergen),
                  onSelected: (value) {
                    final next = {...selected};
                    value ? next.add(allergen) : next.remove(allergen);
                    onChanged(next);
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text('Diğer (isteğe bağlı)', style: textTheme.titleSmall),
        const SizedBox(height: 8),
        LiquidGlassSurface(
          borderRadius: 18,
          child: TextField(
            controller: otherController,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 100,
            onChanged: (_) => onChanged({...selected}),
            decoration: const InputDecoration(
              hintText: 'Örn. çilek, kivi',
              prefixIcon: Icon(Icons.edit_note_rounded),
            ),
          ),
        ),
      ],
    );
  }
}
