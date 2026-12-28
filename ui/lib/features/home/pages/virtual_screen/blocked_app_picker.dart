import 'package:flutter/material.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/virtual_screen_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/omni_glass.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Lets the user pick an installed app that is not in [blocked] yet.
Future<VirtualScreenApp?> pickAppToBlock(
  BuildContext context, {
  required Set<String> blocked,
}) => showOmniGlassCardSheet<VirtualScreenApp>(
  context: context,
  builder: (_) => _BlockedAppPicker(blocked: blocked),
);

class _BlockedAppPicker extends StatefulWidget {
  const _BlockedAppPicker({required this.blocked});

  final Set<String> blocked;

  @override
  State<_BlockedAppPicker> createState() => _BlockedAppPickerState();
}

class _BlockedAppPickerState extends State<_BlockedAppPicker> {
  final _search = TextEditingController();
  late final Future<List<VirtualScreenApp>> _apps =
      VirtualScreenService.listApps();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<VirtualScreenApp> _matches(List<VirtualScreenApp> apps) {
    final query = _search.text.trim().toLowerCase();
    return [
      for (final app in apps)
        if (!widget.blocked.contains(app.packageName) &&
            (app.label.toLowerCase().contains(query) ||
                app.packageName.toLowerCase().contains(query)))
          app,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return OmniGlassCardBody(
      padding: const EdgeInsets.all(18),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.6,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.vscreenBlockApp,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          OmniSettingsSearchField(
            controller: _search,
            hintText: l10n.vscreenSearchApps,
            height: 48,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder(
              future: _apps,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _Message(l10n.vscreenAppsLoadFailed);
                }
                final apps = snapshot.data;
                if (apps == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final matches = _matches(apps);
                if (matches.isEmpty) return _Message(l10n.vscreenNoApps);
                return ListView.builder(
                  itemCount: matches.length,
                  itemBuilder: (context, index) => OmniSettingsTile(
                    title: matches[index].label,
                    subtitle: matches[index].packageName,
                    translateText: false,
                    showChevron: false,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 12,
                    ),
                    onTap: () => Navigator.of(context).pop(matches[index]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(color: context.omniPalette.textSecondary),
    ),
  );
}
