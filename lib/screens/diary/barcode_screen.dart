import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../data/product_lookup.dart';
import '../../router.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/liquid_glass_dialog.dart';
import '../../widgets/liquid_glass_surface.dart';
import '../search/search_screen.dart' show defaultMealForNow;

/// Real camera + barcode scanning (via `mobile_scanner`). Detected codes are
/// resolved by [lookupBarcode]: the bundled verified catalog first, then the
/// Open Food Facts product database over the network.
class BarcodeScreen extends StatefulWidget {
  const BarcodeScreen({super.key, this.day, this.initialMeal});

  final DateTime? day;
  final MealType? initialMeal;

  @override
  State<BarcodeScreen> createState() => _BarcodeScreenState();
}

class _BarcodeScreenState extends State<BarcodeScreen> {
  late final MealType _meal = widget.initialMeal ?? defaultMealForNow();
  final MobileScannerController _controller = MobileScannerController(
    torchEnabled: false,
    detectionSpeed: DetectionSpeed.normal,
  );
  StreamSubscription<BarcodeCapture>? _subscription;

  String? _scannedCode;

  /// Null while the lookup for [_scannedCode] is still in flight.
  ProductLookupResult? _result;
  bool _locked = false;

  @override
  void initState() {
    super.initState();
    _subscription = _controller.barcodes.listen(_onDetect);
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(_controller.dispose());
    super.dispose();
  }

  bool _entering = false;
  Future<void>? _stopping;
  void _onDetect(BarcodeCapture capture) {
    if (!mounted || _locked || _entering) return;
    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue?.trim();
      if (code != null && validProductCode(code)) {
        unawaited(HapticFeedback.lightImpact());
        _accept(code);
        return;
      }
    }
  }

  void _accept(String code) {
    setState(() {
      _scannedCode = code;
      _locked = true;
    });
    if (_controller.value.isRunning) _stopping = _controller.stop();
    unawaited(_lookup(code));
  }

  Future<void> _enterCode() async {
    if (_entering || _locked) return;
    _entering = true;
    final code = await showLiquidGlassBottomSheet<String>(
      context: context,
      builder: (_) => const BarcodeInput(),
    );
    _entering = false;
    if (mounted && code != null) _accept(code);
  }

  /// Set when the scanned code matched one of the user's own foods, so the
  /// diary entry points at that food rather than at the raw barcode.
  String? _customFoodId;

  Future<void> _lookup(String code) async {
    // The user's own foods win over the catalog and Open Food Facts.
    final custom = context.read<AppState>().customFoodForBarcode(code);
    if (custom != null) {
      setState(() {
        _customFoodId = custom.id;
        _result = ProductFound(custom.asFoodItem);
      });
      return;
    }
    setState(() {
      _customFoodId = null;
      _result = null;
    });
    final result = await lookupBarcode(code);
    // Ignore a stale answer if the user already rescanned or left.
    if (!mounted || _scannedCode != code) return;
    setState(() => _result = result);
  }

  Future<void> _rescan() async {
    await _stopping;
    if (!mounted || !_locked) return;
    setState(() {
      _scannedCode = null;
      _result = null;
      _locked = false;
    });
    if (!_controller.value.isRunning) await _controller.start();
  }

  /// Opens the regular food detail so the user picks how many servings they
  /// had and the meal to add it to. Open Food Facts products use 100 g;
  /// bundled and custom foods can have a different serving label.
  void _chooseAmount(FoodItem product) {
    Navigator.of(context).pushReplacement(
      AppRoutes.pushFoodDetail(
        product,
        day: widget.day,
        initialMeal: _meal,
        source: _customFoodId == null
            ? FoodLogSource.barcode
            : FoodLogSource.custom,
        sourceRef: _customFoodId ?? _scannedCode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.brightness == Brightness.dark
          ? theme
          : AppTheme.scanner(
              reduceMotion: MediaQuery.disableAnimationsOf(context),
            ),
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            final w = math.min(size.width * 0.84, 440.0);
            final frame = Rect.fromCenter(
              center: Offset(size.width / 2, size.height * 0.49),
              width: w,
              height: math.min(w * 0.57, size.height * 0.36),
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  scanWindow: frame,
                  overlayBuilder: (_, constraints) => _locked
                      ? const SizedBox.shrink()
                      : _ScannerOverlay(frame: frame),
                  errorBuilder: (context, error) => _ScannerErrorView(
                    day: widget.day,
                    error: error,
                    meal: _meal,
                  ),
                ),
                if (_locked) const ColoredBox(color: Color(0x9908100C)),
                SafeArea(
                  child: Stack(
                    children: [
                      Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                          child: Row(
                            children: [
                              AppBackButton(
                                icon: Icons.close_rounded,
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                              ),
                              const Expanded(
                                child: Text(
                                  'Barkod tara',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              ValueListenableBuilder<MobileScannerState>(
                                valueListenable: _controller,
                                builder: (context, state, _) {
                                  final torchOn =
                                      state.torchState == TorchState.on;
                                  return _RoundIconButton(
                                    icon: torchOn
                                        ? Icons.flash_off_rounded
                                        : Icons.flash_on_rounded,
                                    label: torchOn ? 'Flaşı kapat' : 'Flaşı aç',
                                    onTap: () =>
                                        unawaited(_controller.toggleTorch()),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!_locked)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 16,
                          child: Center(
                            child: LiquidGlassSurface(
                              borderRadius: 26,
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 14,
                                  ),
                                ),
                                onPressed: _enterCode,
                                icon: const Icon(Icons.keyboard_alt_outlined),
                                label: const Text('Barkodu elle gir'),
                              ),
                            ),
                          ),
                        ),
                      // Bottom "found"/"not found" sheet, once a code was scanned.
                      if (_locked)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 16,
                          top: 72,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Theme(
                              data: theme,
                              child: SingleChildScrollView(
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  child: switch (_result) {
                                    null => _LookingUpSheet(
                                      code: _scannedCode!,
                                    ),
                                    ProductFound(
                                      :final food,
                                      :final imageUrl,
                                    ) =>
                                      _ProductFoundSheet(
                                        product: food,
                                        imageUrl: imageUrl,
                                        onChooseAmount: () =>
                                            _chooseAmount(food),
                                        onRescan: _rescan,
                                      ),
                                    ProductNotFound() ||
                                    ProductWithoutNutrition() =>
                                      _ProductNotFoundSheet(
                                        code: _scannedCode!,
                                        nameWithoutNutrition: switch (_result) {
                                          ProductWithoutNutrition(
                                            :final name,
                                          ) =>
                                            name,
                                          _ => null,
                                        },
                                        onRescan: _rescan,
                                        onAddOwn: () => Navigator.of(context)
                                            .pushReplacement(
                                              AppRoutes.pushCustomFood(
                                                barcode: _scannedCode,
                                                day: widget.day,
                                                initialMeal: _meal,
                                              ),
                                            ),
                                      ),
                                    ProductLookupFailed(:final message) =>
                                      _LookupFailedSheet(
                                        message: message,
                                        onRetry: () => _lookup(_scannedCode!),
                                        onRescan: _rescan,
                                      ),
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      borderRadius: 100,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            icon,
            color: Theme.of(context).colorScheme.onSurface,
            size: 22,
            semanticLabel: label,
          ),
        ),
      ),
    );
  }
}

/// Shown by [MobileScanner]'s `errorBuilder` when the camera can't start —
/// most commonly because the camera permission was denied.
class _ScannerErrorView extends StatelessWidget {
  const _ScannerErrorView({required this.error, required this.meal, this.day});
  final DateTime? day;

  final MobileScannerException error;
  final MealType meal;

  @override
  Widget build(BuildContext context) {
    final isPermission =
        error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: const Color(0xFF2B2F2C),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 80, 32, 84),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isPermission
                      ? Icons.no_photography_rounded
                      : Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 56,
                ),
                const SizedBox(height: 16),
                Text(
                  isPermission
                      ? 'Barkod taramak için kamera izni gerekiyor'
                      : 'Kamera başlatılamadı',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isPermission
                      ? 'Ayarlar > Uygulamalar > Denge > İzinler bölümünden kamera iznini açtıktan sonra tekrar dene.'
                      : error.errorCode.message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pushReplacement(
                    AppRoutes.pushSearch(initialMeal: meal, day: day),
                  ),
                  icon: const Icon(Icons.keyboard_rounded),
                  label: const Text('Elle ara'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws the four rounded corner brackets of the scan frame plus a thin
/// center "laser" line, matching the design's overlay SVG.
class _ScanFramePainter extends CustomPainter {
  _ScanFramePainter(this.sweep) : super(repaint: sweep);
  final Animation<double> sweep;
  @override
  void paint(Canvas canvas, Size size) {
    final bracket = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const len = 28.0;
    const r = 16.0;

    void corner(Offset origin, double dx, double dy) {
      final path = Path()
        ..moveTo(origin.dx, origin.dy + dy * len)
        ..lineTo(origin.dx, origin.dy + dy * r)
        ..quadraticBezierTo(origin.dx, origin.dy, origin.dx + dx * r, origin.dy)
        ..lineTo(origin.dx + dx * len, origin.dy);
      canvas.drawPath(path, bracket);
    }

    corner(const Offset(0, 0), 1, 1);
    corner(Offset(size.width, 0), -1, 1);
    corner(Offset(size.width, size.height), -1, -1);
    corner(Offset(0, size.height), 1, -1);

    final line = Paint()..color = const Color(0xFF4CC27F);
    final center = 16 + (size.height - 32) * sweep.value;
    canvas.drawRect(
      Rect.fromLTWH(20, center - 7, size.width - 40, 15),
      line..color = const Color(0x404CC27F),
    );
    canvas.drawRect(
      Rect.fromLTWH(20, center - 1.5, size.width - 40, 3),
      Paint()..color = const Color(0xFF4CC27F),
    );
  }

  @override
  bool shouldRepaint(_ScanFramePainter oldDelegate) =>
      oldDelegate.sweep != sweep;
}

/// Glass result card using the app theme over the dimmed camera.
class _SheetCard extends StatelessWidget {
  const _SheetCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      blursBackdrop: true,
      borderRadius: 24,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

/// Icon tile + title/subtitle header used by the non-product sheets.
class _SheetHeader extends StatelessWidget {
  const _SheetHeader({
    required this.leading,
    required this.leadingBg,
    required this.title,
    required this.subtitle,
  });

  final Widget leading;
  final Color leadingBg;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: leadingBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: leading,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LookingUpSheet extends StatelessWidget {
  const _LookingUpSheet({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return _SheetCard(
      child: _SheetHeader(
        leading: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
        ),
        leadingBg: const Color(0xFFE4F3EA),
        title: 'Ürün aranıyor…',
        subtitle: 'Barkod: $code',
      ),
    );
  }
}

class _ProductFoundSheet extends StatelessWidget {
  const _ProductFoundSheet({
    required this.product,
    required this.imageUrl,
    required this.onChooseAmount,
    required this.onRescan,
  });

  final FoodItem product;
  final String? imageUrl;
  final VoidCallback onChooseAmount;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: Color(0xFFE2F1FA),
      child: Center(
        child: Icon(Icons.inventory_2_rounded, color: Color(0xFF2B97D6)),
      ),
    );
    final muted = TextStyle(
      fontSize: 13,
      color: Theme.of(context).textTheme.bodyMedium?.color,
    );
    return _SheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: imageUrl == null
                      ? placeholder
                      : Image.network(
                          imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => placeholder,
                          loadingBuilder: (context, child, progress) =>
                              progress == null ? child : placeholder,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 14,
                          color: Theme.of(
                            context,
                          ).colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Ürün bulundu',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    Text(product.brand, style: muted),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.surfaceContainerHigh
                  : const Color(0xFFF3F6F4),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _Nutrient(value: '${product.caloriesPer100g}', label: 'kcal'),
                _Nutrient(value: _g(product.proteinG), label: 'protein'),
                _Nutrient(value: _g(product.carbsG), label: 'karb.'),
                _Nutrient(value: _g(product.fatG), label: 'yağ'),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Değerler ${product.servingLabel} içindir',
            style: muted,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onRescan,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.primaryContainer,
                    foregroundColor: Theme.of(
                      context,
                    ).colorScheme.onPrimaryContainer,
                    side: BorderSide.none,
                    minimumSize: const Size.fromHeight(56),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Tekrar tara', textAlign: TextAlign.center),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: onChooseAmount,
                  icon: const Icon(Icons.scale_rounded),
                  label: const Text('Miktar seç'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _g(double v) =>
      '${v == v.roundToDouble() ? v.round() : v.toStringAsFixed(1).replaceAll('.', ',')} g';
}

class _Nutrient extends StatelessWidget {
  const _Nutrient({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).textTheme.bodyMedium?.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductNotFoundSheet extends StatelessWidget {
  const _ProductNotFoundSheet({
    required this.code,
    required this.nameWithoutNutrition,
    required this.onRescan,
    required this.onAddOwn,
  });

  final String code;

  /// Set when the product is listed but has no energy value.
  final String? nameWithoutNutrition;
  final VoidCallback onRescan;
  final VoidCallback onAddOwn;

  @override
  Widget build(BuildContext context) {
    return _SheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _SheetHeader(
            leading: const Icon(
              Icons.search_off_rounded,
              color: Color(0xFFB5651D),
            ),
            leadingBg: const Color(0xFFFDEBE3),
            title: nameWithoutNutrition == null
                ? 'Ürün bulunamadı'
                : 'Kalori bilgisi yok',
            subtitle: nameWithoutNutrition == null
                ? 'Barkod: $code\nBu ürün veritabanında kayıtlı değil.'
                : '$nameWithoutNutrition\nÜrün kayıtlı ama kalori değeri '
                      'girilmemiş. Paketteki değerleri kendin ekleyebilirsin.',
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onAddOwn,
            icon: const Icon(Icons.add_rounded),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            label: const Text('Bu ürünü kendin ekle'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onRescan,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  child: const Text('Tekrar tara'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  child: const Text('Elle ara'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LookupFailedSheet extends StatelessWidget {
  const _LookupFailedSheet({
    required this.message,
    required this.onRetry,
    required this.onRescan,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    return _SheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _SheetHeader(
            leading: const Icon(
              Icons.wifi_off_rounded,
              color: Color(0xFFB5651D),
            ),
            leadingBg: const Color(0xFFFDEBE3),
            title: 'Ürün bilgisi alınamadı',
            subtitle: message,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onRescan,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  child: const Text('Tekrar tara'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  label: const Text('Tekrar dene'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

bool validProductCode(String value) =>
    RegExp(r'^(?:[0-9]{8}|[0-9]{12,14})$').hasMatch(value);

class BarcodeInput extends StatefulWidget {
  const BarcodeInput({super.key});
  @override
  State<BarcodeInput> createState() => _BarcodeInputState();
}

class _BarcodeInputState extends State<BarcodeInput> {
  final form = GlobalKey<FormState>();
  String code = '';
  void submit() {
    if (form.currentState!.validate()) Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Barkodu elle gir',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 14),
          TextFormField(
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Barkod numarası',
              hintText: 'Ambalajdaki rakamlar',
              errorMaxLines: 2,
            ),
            validator: (s) => validProductCode(s ?? '')
                ? null
                : '8, 12, 13 veya 14 rakam gir.',
            onChanged: (s) => code = s,
            onFieldSubmitted: (_) => submit(),
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: submit, child: const Text('Ürünü bul')),
        ],
      ),
    ),
  );
}

class _ScannerOverlay extends StatefulWidget {
  const _ScannerOverlay({required this.frame});
  final Rect frame;
  @override
  State<_ScannerOverlay> createState() => _ScannerOverlayState();
}

class _ScannerOverlayState extends State<_ScannerOverlay>
    with SingleTickerProviderStateMixin {
  late final sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      sweep.stop();
      sweep.value = 0.5;
    } else if (!sweep.isAnimating) {
      sweep.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frame = widget.frame;
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _DimOutside(frame)),
          Positioned.fromRect(
            rect: frame,
            child: CustomPaint(painter: _ScanFramePainter(sweep)),
          ),
          if (frame.top > 145)
            Positioned(
              left: 16,
              right: 16,
              top: frame.top - 62,
              child: const Text(
                'Barkodu çerçeveye hizala',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (frame.top > 165)
            Positioned(
              left: 16,
              right: 16,
              top: frame.bottom + 20,
              child: const Text(
                'Barkod otomatik okunur',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70),
              ),
            ),
        ],
      ),
    );
  }
}

class _DimOutside extends CustomPainter {
  _DimOutside(this.frame);
  final Rect frame;
  @override
  void paint(Canvas canvas, Size size) {
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(frame, const Radius.circular(16)));
    canvas.drawPath(mask, Paint()..color = const Color(0xAA08150F));
  }

  @override
  bool shouldRepaint(_DimOutside oldDelegate) => oldDelegate.frame != frame;
}
