import 'package:flutter/material.dart';
import 'package:ui/features/home/pages/settings/personalization/personalization_text_field.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/agent_personalization.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Edits one profile: the global one, or the override of one Agent.
class PersonalizationProfileEditor extends StatelessWidget {
  const PersonalizationProfileEditor({
    super.key,
    required this.id,
    required this.profile,
    required this.onChanged,
    this.isOverride = false,
  });

  final String id;
  final PersonalizationProfile profile;
  final ValueChanged<PersonalizationProfile> onChanged;
  final bool isOverride;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String hint(String text) =>
        isOverride ? l10n.personalizationUseGlobal : text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _choice(context, 'preset', l10n.personalizationPreset, profile.preset, {
          'balanced': l10n.personalizationPresetBalanced,
          'concise': l10n.personalizationPresetConcise,
          'friendly': l10n.personalizationPresetFriendly,
          'critical_reviewer': l10n.personalizationPresetCriticalReviewer,
          'teacher': l10n.personalizationPresetTeacher,
        }, (value) => onChanged(profile.copyWith(preset: value))),
        _choice(context, 'tone', l10n.personalizationTone, profile.tone, {
          'neutral': l10n.personalizationToneNeutral,
          'warm': l10n.personalizationToneWarm,
          'direct': l10n.personalizationToneDirect,
          'formal': l10n.personalizationToneFormal,
        }, (value) => onChanged(profile.copyWith(tone: value))),
        _choice(context, 'length', l10n.personalizationLength, profile.length, {
          'short': l10n.personalizationLengthShort,
          'medium': l10n.personalizationLengthMedium,
          'detailed': l10n.personalizationLengthDetailed,
        }, (value) => onChanged(profile.copyWith(length: value))),
        const SizedBox(height: 4),
        PersonalizationTextField(
          key: ValueKey('personalization-$id-language'),
          label: l10n.personalizationLanguage,
          hint: hint(l10n.personalizationLanguageHint),
          value: profile.language,
          maxChars: PersonalizationProfile.maxLanguageChars,
          multiline: false,
          onChanged: (value) => onChanged(profile.copyWith(language: value)),
        ),
        const SizedBox(height: 16),
        PersonalizationTextField(
          key: ValueKey('personalization-$id-personality'),
          label: l10n.personalizationPersonality,
          hint: hint(l10n.personalizationPersonalityHint),
          value: profile.personality,
          maxChars: PersonalizationProfile.maxPersonalityChars,
          onChanged: (value) => onChanged(profile.copyWith(personality: value)),
        ),
        const SizedBox(height: 16),
        PersonalizationTextField(
          key: ValueKey('personalization-$id-instructions'),
          label: l10n.personalizationInstructions,
          hint: hint(l10n.personalizationInstructionsHint),
          value: profile.instructions,
          maxChars: PersonalizationProfile.maxInstructionsChars,
          onChanged: (value) =>
              onChanged(profile.copyWith(instructions: value)),
        ),
      ],
    );
  }

  Widget _choice(
    BuildContext context,
    String field,
    String label,
    String value,
    Map<String, String> labels,
    ValueChanged<String> onSelected,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                color: context.omniPalette.textPrimary,
              ),
            ),
          ),
          OmniSettingsDropdown<String>(
            dropdownKey: ValueKey('personalization-$id-$field'),
            value: value,
            options: [
              OmniSettingsOption(
                value: '',
                label: isOverride
                    ? context.l10n.personalizationUseGlobal
                    : context.l10n.personalizationNotSet,
              ),
              for (final MapEntry(:key, value: text) in labels.entries)
                OmniSettingsOption(value: key, label: text),
            ],
            onChanged: (selected) => onSelected(selected ?? ''),
          ),
        ],
      ),
    );
  }
}
