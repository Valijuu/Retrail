import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_shapes.dart';
import '../../domain/activity_type.dart';
import '../../l10n/app_localizations.dart';
import '../../navigation/notification_permission.dart';
import '../../navigation/widgets/notification_refresh.dart';
import '../../tracking/tracking_providers.dart';
import '../home/home_providers.dart';
import '../onboarding/activity_tile.dart';
import '../onboarding/activity_type_ui.dart';
import '../shell/theme_mode_provider.dart';
import 'settings_providers.dart';
import '../../core/theme/theme_context.dart';
import 'widgets/settings_rows.dart';

/// Settings tab: the countdown cue, default activity, language and
/// appearance. Reads the live preference providers; a [SettingsController] writes
/// back. Ports `SettingsPage`.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final controller = ref.read(settingsControllerProvider);

    final activity =
        ref.watch(lastActivityTypeProvider).asData?.value ??
        ActivityType.defaultType;
    final theme =
        ref.watch(themeModeProvider).asData?.value ?? ThemeMode.system;
    final language =
        ref.watch(appLanguageProvider).asData?.value ?? AppLanguage.system;
    final countdownCue =
        ref.watch(countdownCueEnabledProvider).asData?.value ?? true;
    final announce =
        ref.watch(navigationAnnouncementsEnabledProvider).asData?.value ??
        false;
    final bestTime =
        ref.watch(navigationBestTimeEnabledProvider).asData?.value ?? true;
    final turnHints =
        ref.watch(navigationTurnHintsEnabledProvider).asData?.value ?? true;
    final liftDetection =
        ref.watch(liftDetectionEnabledProvider).asData?.value ?? true;
    final notificationsOk =
        ref.watch(notificationPermissionProvider).asData?.value ?? true;

    return RefreshNotificationsOnResume(
      child: Semantics(
        label: l10n.a11ySettingsScreen,
        child: ColoredBox(
          color: colors.surface,
          child: SafeArea(
            child: ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Text(
                    l10n.navSettings,
                    style: text.titleLarge?.copyWith(color: colors.onSurface),
                  ),
                ),

                // Countdown cue (#81).
                _SectionHeader(
                  title: l10n.settingsSectionCountdown,
                  subtitle: l10n.settingsCountdownSubtitle,
                ),
                const SizedBox(height: 8),
                SettingsSwitchRow(
                  icon: Icons.record_voice_over_outlined,
                  label: l10n.settingsCountdownCueLabel,
                  value: countdownCue,
                  onChanged: controller.setCountdownCue,
                ),
                const SizedBox(height: 16),

                // Navigation announcements (#166).
                _SectionHeader(
                  title: l10n.settingsSectionNavigation,
                  subtitle: l10n.settingsNavigationSubtitle,
                ),
                const SizedBox(height: 8),
                SettingsSwitchRow(
                  icon: Icons.navigation_outlined,
                  label: l10n.settingsNavigationLabel,
                  value: announce,
                  onChanged: controller.setNavigationAnnouncements,
                  enabled: notificationsOk,
                  hint: notificationsOk
                      ? null
                      : l10n.settingsNavigationNeedsNotifications,
                  onDisabledTap: () => _allowNotifications(ref),
                ),
                SettingsSwitchRow(
                  icon: Icons.timer_outlined,
                  label: l10n.settingsNavigationBestLabel,
                  value: bestTime,
                  onChanged: controller.setNavigationBestTime,
                  enabled: announce && notificationsOk,
                ),
                SettingsSwitchRow(
                  icon: Icons.turn_right_outlined,
                  label: l10n.settingsNavigationTurnsLabel,
                  value: turnHints,
                  onChanged: controller.setNavigationTurnHints,
                  enabled: announce && notificationsOk,
                ),
                const SizedBox(height: 16),

                // Default activity.
                _SectionHeader(
                  title: l10n.settingsSectionActivity,
                  subtitle: l10n.settingsActivitySubtitle,
                ),
                const SizedBox(height: 8),
                _ActivitySummaryRow(
                  activity: activity,
                  onTap: () => _pickActivity(context, ref, activity),
                ),
                const SizedBox(height: 16),

                // Lift detection on ski and snowboard rides (#196).
                _SectionHeader(
                  title: l10n.settingsSectionLifts,
                  subtitle: l10n.settingsLiftsSubtitle,
                ),
                const SizedBox(height: 8),
                SettingsSwitchRow(
                  icon: Icons.airline_seat_recline_normal_outlined,
                  label: l10n.settingsLiftsLabel,
                  value: liftDetection,
                  onChanged: controller.setLiftDetection,
                ),
                const SizedBox(height: 16),

                // Language.
                _SectionHeader(
                  title: l10n.settingsSectionLanguage,
                  subtitle: l10n.settingsLanguageSubtitle,
                ),
                const SizedBox(height: 8),
                SettingsOptionRow(
                  label: l10n.settingsLanguageSystem,
                  selected: language == AppLanguage.system,
                  onTap: () => controller.setLanguage(AppLanguage.system),
                ),
                SettingsOptionRow(
                  label: l10n.settingsLanguageGerman,
                  selected: language == AppLanguage.german,
                  onTap: () => controller.setLanguage(AppLanguage.german),
                ),
                SettingsOptionRow(
                  label: l10n.settingsLanguageEnglish,
                  selected: language == AppLanguage.english,
                  onTap: () => controller.setLanguage(AppLanguage.english),
                ),
                const SizedBox(height: 16),

                // Appearance / theme.
                _SectionHeader(
                  title: l10n.settingsSectionTheme,
                  subtitle: l10n.settingsThemeSubtitle,
                ),
                const SizedBox(height: 8),
                SettingsOptionRow(
                  label: l10n.settingsThemeSystem,
                  selected: theme == ThemeMode.system,
                  onTap: () => controller.setTheme(ThemeMode.system),
                ),
                SettingsOptionRow(
                  label: l10n.settingsThemeLight,
                  selected: theme == ThemeMode.light,
                  onTap: () => controller.setTheme(ThemeMode.light),
                ),
                SettingsOptionRow(
                  label: l10n.settingsThemeDark,
                  selected: theme == ThemeMode.dark,
                  onTap: () => controller.setTheme(ThemeMode.dark),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Asks for the notification permission; when it can no longer be asked,
  /// opens the app's system settings. Either way the state is read again.
  Future<void> _allowNotifications(WidgetRef ref) async {
    final granted = await ref
        .read(notificationPermissionSourceProvider)
        .request();
    if (granted) {
      ref.invalidate(notificationPermissionProvider);
    } else {
      // Read again when the rider comes back (RefreshNotificationsOnResume).
      await ref.read(rideRecordingControllerProvider).openAppSettings();
    }
  }

  Future<void> _pickActivity(
    BuildContext context,
    WidgetRef ref,
    ActivityType current,
  ) async {
    final selected = await showDialog<ActivityType>(
      context: context,
      builder: (_) => _ActivityPickerDialog(current: current),
    );
    if (selected != null) {
      await ref.read(settingsControllerProvider).setDefaultActivity(selected);
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, right: 16, top: 4),
          child: Text(
            title,
            style: text.labelSmall?.copyWith(color: colors.subtleText),
          ),
        ),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            subtitle,
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _ActivitySummaryRow extends StatelessWidget {
  const _ActivitySummaryRow({required this.activity, required this.onTap});
  final ActivityType activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: colors.surfaceContainer,
        borderRadius: AppShapes.card,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppShapes.card,
          child: Semantics(
            button: true,
            label: l10n.a11yChangeActivity,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  activity.glyph(size: 24, color: colors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      activity.label(l10n),
                      style: text.bodyLarge?.copyWith(color: colors.onSurface),
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_right,
                    size: 24,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityPickerDialog extends StatefulWidget {
  const _ActivityPickerDialog({required this.current});
  final ActivityType current;

  @override
  State<_ActivityPickerDialog> createState() => _ActivityPickerDialogState();
}

class _ActivityPickerDialogState extends State<_ActivityPickerDialog> {
  late ActivityType _selected = widget.current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppShapes.dialog,
        ),
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.settingsActivityDialogTitle,
              style: text.titleLarge?.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: 16),
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // Fixed tile height (not aspect ratio) so every tile is the same
              // size and fits the longest EN/DE label, regardless of width.
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 94,
              ),
              children: [
                for (final type in ActivityType.values)
                  ActivityTile(
                    type: type,
                    selected: _selected == type,
                    onTap: () {
                      setState(() => _selected = type);
                      Navigator.of(context).pop(type);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
