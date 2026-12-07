import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_spacing.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/features/ask_guardup/ask_guardup.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/state/app_state_view.dart';
import 'settings_panel.dart';

/// Ask GuardUp section: the Gemini API key and model. Saved on its own, not
/// with the other settings, because the key is stored apart from them.
class AssistantSettingsCard extends ConsumerStatefulWidget {
  const AssistantSettingsCard({super.key});

  @override
  ConsumerState<AssistantSettingsCard> createState() =>
      _AssistantSettingsCardState();
}

class _AssistantSettingsCardState extends ConsumerState<AssistantSettingsCard> {
  final _apiKeyController = TextEditingController();
  final _modelController = TextEditingController();
  final _isSaving = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _apiKeyController.dispose();
    _modelController.dispose();
    _isSaving.dispose();
    super.dispose();
  }

  Future<void> _write(Future<void> Function() action, String success) async {
    _isSaving.value = true;
    try {
      await action();
      if (!mounted) return;
      _apiKeyController.clear();
      AppSnackbar.show(message: success, type: SnackbarType.success);
    } on ApiException catch (error) {
      if (!mounted) return;
      AppSnackbar.show(message: error.message, type: SnackbarType.error);
    } finally {
      if (mounted) _isSaving.value = false;
    }
  }

  Future<void> _save() => _write(
    () => ref
        .read(assistantConfigControllerProvider.notifier)
        .save(apiKey: _apiKeyController.text, model: _modelController.text),
    context.l10n.assistantSettingsSaved,
  );

  Future<void> _removeKey() async {
    final l10n = context.l10n;
    final result = await AppPopup.showWarning(
      context,
      title: l10n.assistantRemoveKeyTitle,
      message: l10n.assistantRemoveKeyMessage,
      confirmLabel: l10n.assistantRemoveKey,
    );
    if (result?.action != PopupAction.confirm || !mounted) return;
    await _write(
      ref.read(assistantConfigControllerProvider.notifier).removeApiKey,
      l10n.assistantKeyRemoved,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final asyncConfig = ref.watch(assistantConfigControllerProvider);

    ref.listen(assistantConfigControllerProvider, (_, next) {
      final model = next.value?.model;
      if (model != null) _modelController.text = model;
    });

    return asyncConfig.when(
      loading: () => const AppStateView.loading(),
      error: (_, _) => AppStateView.error(
        message: l10n.assistantSettingsLoadFailed,
        onAction: () => ref.invalidate(assistantConfigControllerProvider),
      ),
      data: (config) {
        if (_modelController.text.isEmpty) _modelController.text = config.model;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SettingsPanel(
              icon: Icons.auto_awesome_outlined,
              title: l10n.assistantSettingsTitle,
              description: l10n.assistantSettingsDescription,
              accent: config.hasApiKey ? context.colors.success : null,
              child: ValueListenableBuilder<bool>(
                valueListenable: _isSaving,
                builder: (context, isSaving, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SettingsFieldGrid(
                      children: [
                        SettingsField(
                          label: l10n.assistantApiKeyLabel,
                          isRequired: false,
                          help: config.hasApiKey
                              ? l10n.assistantApiKeySaved(
                                  config.apiKeyHint ?? '',
                                )
                              : l10n.assistantApiKeyMissing,
                          child: AppTextField(
                            type: AppTextFieldType.password,
                            // Stops the browser filling in the login password.
                            autofillHints: const [],
                            controller: _apiKeyController,
                            decoration: InputDecoration(
                              hintText: l10n.assistantApiKeyHint,
                            ),
                          ),
                        ),
                        SettingsField(
                          label: l10n.assistantModelLabel,
                          help: l10n.assistantModelHelp,
                          child: AppTextField(controller: _modelController),
                        ),
                      ],
                    ),
                    AppSpacing.lg.h,
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: [
                        AppButton(
                          text: l10n.assistantSave,
                          size: ButtonSize.normal,
                          fullWidth: false,
                          isLoading: isSaving,
                          onPressed: _save,
                        ),
                        if (config.hasApiKey)
                          AppButton(
                            text: l10n.assistantRemoveKey,
                            type: ButtonType.secondaryOff,
                            size: ButtonSize.normal,
                            fullWidth: false,
                            enabled: !isSaving,
                            onPressed: _removeKey,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            AppSpacing.lg.h,
            SettingsNote(text: l10n.assistantSettingsNote),
          ],
        );
      },
    );
  }
}
