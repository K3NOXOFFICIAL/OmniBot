import 'package:ui/features/home/pages/command_overlay/widgets/chat_input_area.dart';

/// Host-owned preferences and destinations shown next to the options an Agent
/// declares. A null member means the row does not apply to this Agent.
class AcpHostSettings {
  const AcpHostSettings({
    this.modelLabel,
    this.permissionMode,
    this.permissionModes = AgentPermissionMode.values,
    this.onPermissionModeChanged,
    this.loadEnabledMcpCount,
    this.openContextLimit,
    this.openMcpServers,
    this.openProviders,
    this.openAgentSettings,
  });

  final String? modelLabel;
  final AgentPermissionMode? permissionMode;
  final List<AgentPermissionMode> permissionModes;
  final Future<void> Function(AgentPermissionMode mode)?
  onPermissionModeChanged;
  final Future<int> Function()? loadEnabledMcpCount;
  final Future<void> Function()? openContextLimit;
  final Future<void> Function()? openMcpServers;
  final Future<void> Function()? openProviders;
  final Future<void> Function()? openAgentSettings;
}

enum AcpConfigRole { model, effort, permission, contextLimit, other }

final RegExp _permissionValue = RegExp(
  r'read-?only|full-?access|bypass|accept-?edits|dont-?ask|auto-?review|yolo',
);

/// Which host row a declared option replaces. A `mode` option counts as the
/// permission control only when its values are permission levels: build/plan
/// style modes choose behaviour and leave the host permission in effect.
AcpConfigRole acpConfigRole(Map<String, dynamic> option) {
  final id = option['id']?.toString();
  final category = option['category'];
  if (category == 'model' || id == 'model') return AcpConfigRole.model;
  if (category == 'thought_level' || id == 'reasoning_effort') {
    return AcpConfigRole.effort;
  }
  if (id == 'context_window' || id == 'context_limit') {
    return AcpConfigRole.contextLimit;
  }
  if (id == 'approval_policy' || id == 'sandbox_mode') {
    return AcpConfigRole.permission;
  }
  if (category == 'mode' || id == 'mode') {
    final items = (option['options'] as List? ?? const []).whereType<Map>();
    final isPermission = items
        .expand(
          (item) => item['options'] is List
              ? (item['options'] as List).whereType<Map>()
              : [item],
        )
        .any((item) {
          final value = item['value'].toString().replaceAllMapped(
            RegExp('([a-z])([A-Z])'),
            (match) => '${match[1]}-${match[2]}',
          );
          return _permissionValue.hasMatch(
            value.toLowerCase().replaceAll('_', '-'),
          );
        });
    if (isPermission) return AcpConfigRole.permission;
  }
  return AcpConfigRole.other;
}

String acpPermissionLabel(AgentPermissionMode mode, {required bool english}) =>
    switch (mode) {
      AgentPermissionMode.readOnly => english ? 'Read only' : '只读',
      AgentPermissionMode.defaultMode => english ? 'Workspace write' : '工作区读写',
      AgentPermissionMode.autoReview => english ? 'Auto review' : '自动审查',
      AgentPermissionMode.fullAccess => english ? 'Full access' : '完全访问权限',
    };

String acpPermissionDescription(
  AgentPermissionMode mode, {
  required bool english,
}) => switch (mode) {
  AgentPermissionMode.readOnly =>
    english ? 'Reads files, changes nothing' : '仅读取文件，不做修改',
  AgentPermissionMode.defaultMode =>
    english
        ? 'Edits the workspace, asks before anything else'
        : '可修改工作区，其他操作先询问',
  AgentPermissionMode.autoReview =>
    english ? 'Requests are reviewed automatically' : '自动审查操作请求',
  AgentPermissionMode.fullAccess =>
    english ? 'Runs everything without asking' : '执行所有操作且不再询问',
};
