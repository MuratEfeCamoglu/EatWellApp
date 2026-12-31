import '../../theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../data/auth.dart';
import '../../router.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/glass_notice.dart';
import '../../widgets/liquid_glass_dialog.dart';
import '../../widgets/section_card.dart';
import '../auth/cloud_consent_screen.dart' show syncStatusLabel;

/// Denge's Settings screen (project/Settings.dc.html / Settings-dark.dc.html):
/// grouped reminder/appearance/account rows (reminders open the shared
/// [NotificationsScreen]), "Bu cihazdaki verileri sil" (KVKK: erase everything
/// stored on the device), "Hesabımı sil" (the cloud copy too) and a log-out
/// button.
/// Reached from the Profile tab's gear icon / "Ayarlar" row.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// What the account section is busy with; its buttons are off meanwhile.
  String? _busy;

  Future<bool> _ask({
    required String title,
    required String content,
    required String confirm,
    bool destructive = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => LiquidGlassAlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: destructive
                ? TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  )
                : null,
            child: Text(confirm),
          ),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  Future<void> _confirmSignOut() async {
    final state = context.read<AppState>();
    if (!await _ask(
      title: 'Çıkış yapılsın mı?',
      content: state.hasCloudConsent
          ? 'Önce son kayıtların buluta gönderilir. Kayıtların bu telefonda '
                'da hesabına bağlı kalır; yeniden giriş yaptığında ulaşabilirsin.'
          : 'Bulut yedeklemen kapalı, kayıtların yalnızca bu telefonda. '
                'Hesabına bağlı kalırlar; yeniden giriş yaptığında '
                'ulaşabilirsin. Uygulamayı kaldırırsan kaybolurlar.',
      confirm: 'Çıkış yap',
    )) {
      return;
    }
    setState(() => _busy = 'Kayıtların gönderiliyor…');
    try {
      final sent = await state.sendBeforeSignOut();
      if (!mounted) return;
      setState(() => _busy = null);
      if (!sent &&
          !await _ask(
            title: 'Son kayıtların gönderilemedi',
            content:
                'Bazı değişikliklerin buluta ulaşmamış olabilir. Çıkarsan bu '
                'telefonda hesabına bağlı kalır ve yeniden giriş yaptığında '
                'gönderilir. O zamana kadar başka telefonda görünmez; '
                'uygulamayı kaldırırsan kaybolur.',
            confirm: 'Yine de çık',
          )) {
        return;
      }
      if (!mounted) return;
      setState(() => _busy = 'Çıkış yapılıyor…');
      await state.signOut();
    } on AuthFailure catch (failure) {
      _showError(failure.message);
      return;
    } finally {
      if (mounted) setState(() => _busy = null);
    }
    _leave(state, 'Çıkış yapıldı');
  }

  Future<void> _confirmDeleteAccount() async {
    if (!await _ask(
      title: 'Hesabın silinsin mi?',
      content:
          'Hesabın, buluttaki yedeğin ve bu telefonda hesabına bağlı bütün '
          'kayıtlar kalıcı olarak silinecek. Bu işlem geri alınamaz.\n\n'
          'Başka bir telefonda da giriş yaptıysan oradaki kopya o telefonda '
          'kalır.',
          confirm: 'Kalıcı olarak sil',
          destructive: true,
        ) ||
        !mounted) {
      return;
    }
    final state = context.read<AppState>();
    setState(() => _busy = 'Hesabın siliniyor…');
    try {
      await state.deleteAccount();
    } on AuthFailure catch (failure) {
      _showError(
        failure.code == AuthFailureCode.localCleanup
            ? failure.message
            : 'Hesap silme tamamlanamadı, bu telefondaki kayıtların duruyor. '
                  '${failure.message}',
      );
      return;
    } catch (_) {
      _showError('Hesap silme tamamlanamadı. Lütfen tekrar dene.');
      return;
    } finally {
      if (mounted) setState(() => _busy = null);
    }
    _leave(state, 'Hesabın silindi');
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(glassNotice(error: true, content: Text(message)));
  }

  /// The session ended: start over with the offline profile.
  void _leave(AppState state, String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.removeCurrentSnackBar();
    Navigator.of(context).pushNamedAndRemoveUntil(
      state.setupComplete ? AppRoutes.main : AppRoutes.onboarding,
      (_) => false,
    );
    messenger.showSnackBar(glassNotice(content: Text(message)));
  }

  Future<void> _confirmDeleteAll() async {
    final signedIn = context.read<AppState>().isSignedIn;
    if (!await _ask(
      title: 'Bu cihazdaki veriler silinsin mi?',
      content:
          'Günlük kayıtların, su ve kilo geçmişin, kendi eklediğin '
          'yiyecekler, profilin ve ayarların bu cihazdan kalıcı olarak '
          'silinecek. Bu işlem geri alınamaz.'
          '${signedIn ? '\n\nHesabın ve varsa buluttaki yedeğin silinmez. '
                    'Onları da silmek için “Hesabımı sil” seçeneğini kullan.' : ''}',
          confirm: 'Sil',
          destructive: true,
        ) ||
        !mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await context.read<AppState>().deleteAllData();
    } catch (_) {
      messenger.showSnackBar(
        glassNotice(
          error: true,
          content: Text('Veriler silinemedi, lütfen tekrar dene.'),
        ),
      );
      return;
    }
    navigator.pushNamedAndRemoveUntil(AppRoutes.onboarding, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final signedIn = context.select((AppState state) => state.account != null);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.pageInset(context),
                  8,
                  AppSpacing.pageInset(context),
                  0,
                ),
                child: Row(
                  children: [
                    const AppBackButton(),
                    Expanded(
                      child: Text(
                        'Ayarlar',
                        textAlign: TextAlign.center,
                        style: textTheme.titleSmall?.copyWith(fontSize: 16),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.pageInset(context),
                  24,
                  AppSpacing.pageInset(context),
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SectionHeader('BİLDİRİMLER'),
                    const SizedBox(height: 8),
                    SectionCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Consumer<AppState>(
                        builder: (context, state, _) => _NavRow(
                          icon: Icons.notifications_none_rounded,
                          title: 'Hatırlatıcılar',
                          trailingText: state.notificationSettings.anyEnabled
                              ? 'Açık'
                              : 'Kapalı',
                          onTap: () => Navigator.of(
                            context,
                          ).push(AppRoutes.pushNotifications()),
                        ),
                      ),
                    ),
                    SizedBox(height: AppSpacing.sectionGap(context, light: 24)),
                    _SectionHeader('GÖRÜNÜM'),
                    const SizedBox(height: 8),
                    SectionCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Consumer<AppState>(
                        builder: (context, state, _) => Column(
                          children: [
                            _SwitchRow(
                              icon: Icons.dark_mode_rounded,
                              title: 'Karanlık mod',
                              subtitle: 'Göz yormayan koyu tema',
                              value: state.themeMode == ThemeMode.dark,
                              onChanged: (v) =>
                                  context.read<AppState>().setThemeMode(
                                    v ? ThemeMode.dark : ThemeMode.light,
                                  ),
                            ),
                            _NavRow(
                              icon: Icons.language_rounded,
                              title: 'Erişilebilirlik',
                              showTopDivider: true,
                              onTap: () => Navigator.of(
                                context,
                              ).push(AppRoutes.pushLanguageAccessibility()),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: AppSpacing.sectionGap(context, light: 24)),
                    _SectionHeader('HESAP VE VERİLER'),
                    const SizedBox(height: 8),
                    SectionCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          if (signedIn)
                            _NavRow(
                              icon: Icons.lock_outline_rounded,
                              title: 'Şifreyi değiştir',
                              onTap: () => Navigator.of(
                                context,
                              ).push(AppRoutes.pushNewPassword()),
                            ),
                          _NavRow(
                            icon: Icons.delete_forever_rounded,
                            title: 'Bu cihazdaki verileri sil',
                            showTopDivider: signedIn,
                            onTap: _busy == null ? _confirmDeleteAll : null,
                          ),
                          if (signedIn)
                            _NavRow(
                              icon: Icons.person_remove_outlined,
                              title: 'Hesabımı sil',
                              showTopDivider: true,
                              onTap: _busy == null
                                  ? _confirmDeleteAccount
                                  : null,
                            ),
                        ],
                      ),
                    ),
                    SizedBox(height: AppSpacing.sectionGap(context, light: 24)),
                    Consumer<AppState>(
                      builder: (context, state, _) {
                        final account = state.account;
                        if (account != null) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SectionCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: _NavRow(
                                  icon: Icons.cloud_outlined,
                                  title: 'Bulut yedekleme',
                                  trailingText: syncStatusLabel(
                                    state.syncStatus,
                                  ),
                                  onTap: () => Navigator.of(
                                    context,
                                  ).push(AppRoutes.pushCloudConsent()),
                                ),
                              ),
                              SizedBox(height: AppSpacing.sectionGap(context)),
                              Text(
                                'Giriş yapıldı: ${account.email}',
                                textAlign: TextAlign.center,
                                style: textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 56,
                                child: ElevatedButton.icon(
                                  onPressed: _busy == null
                                      ? _confirmSignOut
                                      : null,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: scheme.error.withValues(
                                      alpha: 0.12,
                                    ),
                                    foregroundColor: scheme.error,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  icon: _busy == null
                                      ? const Icon(
                                          Icons.logout_rounded,
                                          size: 20,
                                        )
                                      : const SizedBox.square(
                                          dimension: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                  label: Text(_busy ?? 'Çıkış yap'),
                                ),
                              ),
                            ],
                          );
                        }
                        // Local-only builds have no accounts to sign in to.
                        if (!state.accountsAvailable) {
                          return const SizedBox.shrink();
                        }
                        return SizedBox(
                          height: 56,
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.of(
                              context,
                            ).pushNamed(AppRoutes.login),
                            icon: const Icon(Icons.login_rounded, size: 20),
                            label: const Text('Giriş yap veya hesap oluştur'),
                          ),
                        );
                      },
                    ),
                    SizedBox(height: AppSpacing.sectionGap(context)),
                    Center(
                      child: Text(
                        'Denge · Sürüm 1.0.0',
                        style: textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: context.dengeColors.trackBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 20),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      child: Row(
        children: [
          _RowIcon(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: textTheme.bodyMedium),
                ],
              ),
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailingText,
    this.showTopDivider = false,
  });

  final IconData icon;
  final String title;
  final String? trailingText;
  final bool showTopDivider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: showTopDivider
              ? BoxDecoration(
                  border: Border(
                    top: BorderSide(color: context.dengeColors.divider),
                  ),
                )
              : null,
          constraints: const BoxConstraints(minHeight: 64),
          child: Row(
            children: [
              _RowIcon(icon),
              const SizedBox(width: 12),
              Expanded(
                // The status moves below the title when large text doesn't fit.
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(
                      title,
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (trailingText != null)
                      Text(
                        trailingText!,
                        style: textTheme.bodySmall?.copyWith(fontSize: 14),
                      ),
                  ],
                ),
              ),
              if (trailingText != null) const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: textTheme.bodyMedium?.color,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
