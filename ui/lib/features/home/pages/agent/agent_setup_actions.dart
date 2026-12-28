import 'package:flutter/material.dart';
import 'package:ui/services/agent_runtime_service.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/settings_detail_sheet.dart';

/// Returns the updated catalog, or null when the user cancelled or it failed.
Future<AcpAgentCatalog?> duplicateAgentSetup(
  BuildContext context,
  AcpAgentProfile agent, {
  required bool english,
}) => _run(english, () async {
  final catalog = await AgentRuntimeService.duplicateAgent(agent.id);
  showToast(
    english
        ? 'Setup added with its own configuration and sign-in.'
        : '已添加副本，配置和登录信息相互独立。',
    type: ToastType.success,
  );
  return catalog;
});

Future<AcpAgentCatalog?> setAgentOwnLogin(
  AcpAgentProfile agent, {
  required bool enabled,
  required bool english,
}) => _run(
  english,
  () => AgentRuntimeService.setAgentOwnLogin(agent.id, enabled: enabled),
);

Future<AcpAgentCatalog?> renameAgentSetup(
  BuildContext context,
  AcpAgentProfile agent, {
  required bool english,
}) async {
  final name = (await AppDialog.input(
    context,
    title: english ? 'Rename Agent' : '重命名 Agent',
    hintText: english ? 'Name' : '名称',
    initialValue: agent.name,
    confirmText: english ? 'Save' : '保存',
    cancelText: english ? 'Cancel' : '取消',
  ))?.trim();
  if (name == null || name == agent.name) return null;
  if (name.isEmpty) {
    showToast(english ? 'Name is required' : '名称不能为空', type: ToastType.warning);
    return null;
  }
  return _run(
    english,
    () => AgentRuntimeService.saveAgent(
      AcpAgentProfile(
        id: agent.id,
        name: name,
        description: agent.description,
        command: agent.command,
        arguments: agent.arguments,
        environment: agent.environment,
        enabled: agent.enabled,
      ),
    ),
  );
}

Future<AcpAgentCatalog?> deleteAgentSetup(
  BuildContext context,
  AcpAgentProfile agent, {
  required bool english,
}) async {
  final confirmed = await showSettingsDetailSheet<bool>(
    context: context,
    builder: (sheetContext) => SettingsDetailSheet(
      title: english ? 'Delete ${agent.name}?' : '删除“${agent.name}”？',
      body: Text(
        agent.baseHarnessId != null
            ? (english
                  ? 'Removes this setup from the app. Its config folder, including any sign-in, stays in the terminal environment.'
                  : '将从应用中移除此副本。其配置文件夹（包括登录信息）会保留在终端环境中。')
            : (english
                  ? 'This removes “${agent.name}” without uninstalling its command.'
                  : '将删除“${agent.name}”的配置，不会卸载对应命令。'),
      ),
      actions: [
        TextButton(
          style: settingsDetailSheetActionStyle(sheetContext),
          onPressed: () => Navigator.of(sheetContext).pop(false),
          child: Text(english ? 'Cancel' : '取消'),
        ),
        TextButton(
          key: Key('agent-delete-confirm-${agent.id}'),
          style: settingsDetailSheetActionStyle(
            sheetContext,
            foregroundColor: const Color(0xFFE05252),
          ),
          onPressed: () => Navigator.of(sheetContext).pop(true),
          child: Text(english ? 'Delete' : '删除'),
        ),
      ],
    ),
  );
  if (confirmed != true) return null;
  return _run(english, () => AgentRuntimeService.deleteAgent(agent.id));
}

Future<AcpAgentCatalog?> _run(
  bool english,
  Future<AcpAgentCatalog> Function() action,
) async {
  try {
    return await action();
  } catch (error) {
    showToast(
      formatAgentRuntimeErrorForUser(error, english: english),
      type: ToastType.error,
    );
    return null;
  }
}
