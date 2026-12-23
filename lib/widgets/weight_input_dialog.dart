import 'package:flutter/material.dart';

import 'liquid_glass_surface.dart';
import 'weight_ruler_picker.dart';

/// Shows a glass weight scale and returns the entered value, or
/// null if cancelled. [validate] may return an error message for values
/// that are numeric and in range but otherwise unacceptable.
Future<double?> showWeightInputDialog(
  BuildContext context, {
  required String title,
  required double initialKg,
  String? Function(double value)? validate,
}) {
  return showDialog<double>(
    context: context,
    builder: (context) => _WeightInputDialog(
      title: title,
      initialKg: initialKg,
      validate: validate,
    ),
  );
}

/// Owns its [TextEditingController] so the controller outlives the
/// dialog's closing animation and is disposed only when the dialog is
/// actually removed from the tree.
class _WeightInputDialog extends StatefulWidget {
  const _WeightInputDialog({
    required this.title,
    required this.initialKg,
    required this.validate,
  });

  final String title;
  final double initialKg;
  final String? Function(double value)? validate;

  @override
  State<_WeightInputDialog> createState() => _WeightInputDialogState();
}

class _WeightInputDialogState extends State<_WeightInputDialog> {
  late final _controller = TextEditingController(
    text: _formatKg(widget.initialKg),
  );
  final _focusNode = FocusNode();
  late double _selectedKg = widget.initialKg.isFinite
      ? widget.initialKg
            .clamp(WeightRulerPicker.minKg, WeightRulerPicker.maxKg)
            .toDouble()
      : 70;
  bool _editing = false;
  String? _error;

  static String _formatKg(double value) =>
      value.toString().replaceAll('.', ',');

  double? _readValue() {
    final value = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    if (value == null ||
        !value.isFinite ||
        value < WeightRulerPicker.minKg ||
        value > WeightRulerPicker.maxKg) {
      return null;
    }
    return value;
  }

  void _onRulerChanged(double value) {
    _controller.text = _formatKg(value);
    setState(() {
      _selectedKg = value;
      _error = null;
    });
  }

  void _onTextChanged(String _) {
    final value = _readValue();
    setState(() {
      if (value != null) _selectedKg = value;
      _error = null;
    });
  }

  void _startEditing() {
    setState(() => _editing = true);
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editing) _focusNode.requestFocus();
    });
  }

  void _finishEditing() {
    final value = _readValue();
    if (value == null) {
      setState(() => _error = '30–300 kg arasında bir değer gir.');
      return;
    }
    _focusNode.unfocus();
    setState(() {
      _selectedKg = value;
      _editing = false;
      _error = null;
    });
  }

  void _startRulerInteraction() {
    _focusNode.unfocus();
    _controller.text = _formatKg(_selectedKg);
    if (_editing || _error != null) {
      setState(() {
        _editing = false;
        _error = null;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _readValue();
    if (value == null) {
      setState(() => _error = '30–300 kg arasında bir değer gir.');
      return;
    }
    final error = widget.validate?.call(value);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final numberStyle = theme.textTheme.displaySmall!.copyWith(
      color: scheme.onSurface,
      fontSize: 48,
      fontWeight: FontWeight.w700,
      letterSpacing: -1.5,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 400),
      child: LiquidGlassSurface(
        blursBackdrop: true,
        borderRadius: 32,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        widget.title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  LiquidGlassSurface(
                    pressScale: 0.96,
                    child: SizedBox.square(
                      dimension: 44,
                      child: IconButton(
                        tooltip: 'Vazgeç',
                        onPressed: () => Navigator.of(context).pop(),
                        color: scheme.onSurfaceVariant,
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (_editing)
                TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  style: numberStyle,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  onChanged: _onTextChanged,
                  onSubmitted: (_) => _finishEditing(),
                  decoration: InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    suffixText: 'kg',
                    suffixStyle: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'Elle girişi tamamla',
                      onPressed: _finishEditing,
                      icon: const Icon(Icons.check_rounded),
                    ),
                  ),
                )
              else
                Semantics(
                  button: true,
                  label: '${_formatKg(_selectedKg)} kilogram. Elle düzenle',
                  onTap: _startEditing,
                  excludeSemantics: true,
                  child: Tooltip(
                    message: 'Kiloyu elle gir',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: _startEditing,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(_formatKg(_selectedKg), style: numberStyle),
                              const SizedBox(width: 8),
                              Text(
                                'kg',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              WeightRulerPicker(
                value: _selectedKg,
                isEditing: _editing,
                onChanged: _onRulerChanged,
                onInteractionStart: _startRulerInteraction,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _submit,
                child: const Text('Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
