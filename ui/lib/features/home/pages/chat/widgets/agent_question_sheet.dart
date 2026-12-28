import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ui/features/home/pages/chat/adapters/agent_question_form.dart';
import 'package:ui/features/home/pages/chat/services/agent_question_sheet_controller.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/utils/ui.dart';

const double _kMaxHeightFactor = 0.85;
const double _kMinRowHeight = 48;
final RegExp _recommendedSuffix = RegExp(
  r'\s*\(recommended\)\s*$',
  caseSensitive: false,
);

/// Shows the questions of one agent request. The future completes when the
/// sheet is gone; the answers stay in [draft].
Future<void> showAgentQuestionSheet(
  BuildContext context, {
  required AgentQuestionDraft draft,
  required ValueListenable<bool> requestEnded,
  required Future<bool> Function() onSubmit,
  required Future<bool> Function() onDismissRequest,
}) {
  final palette = context.omniPalette;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.isDarkTheme
        ? palette.surfaceSecondary
        : palette.surfacePrimary,
    barrierColor: palette.overlayScrim,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => AgentQuestionSheet(
      draft: draft,
      requestEnded: requestEnded,
      onSubmit: onSubmit,
      onDismissRequest: onDismissRequest,
    ),
  );
}

class AgentQuestionSheet extends StatefulWidget {
  const AgentQuestionSheet({
    super.key,
    required this.draft,
    required this.requestEnded,
    required this.onSubmit,
    required this.onDismissRequest,
  });

  final AgentQuestionDraft draft;
  final ValueListenable<bool> requestEnded;
  final Future<bool> Function() onSubmit;
  final Future<bool> Function() onDismissRequest;

  @override
  State<AgentQuestionSheet> createState() => _AgentQuestionSheetState();
}

class _AgentQuestionSheetState extends State<AgentQuestionSheet> {
  final Map<String, TextEditingController> _text =
      <String, TextEditingController>{};
  late final List<GlobalKey> _tabKeys;
  late int _shownTab;
  bool _closing = false;

  AgentQuestionDraft get _draft => widget.draft;
  List<AgentQuestion> get _questions => _draft.form.questions;

  @override
  void initState() {
    super.initState();
    for (final question in _questions.where((q) => q.acceptsText)) {
      _text[question.name] = TextEditingController(
        text: _draft.typed(question),
      );
    }
    _tabKeys = [for (final _ in _questions) GlobalKey()];
    _shownTab = _draft.tab;
    _draft.addListener(_handleDraftChanged);
    widget.requestEnded.addListener(_handleRequestEnded);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealTab());
  }

  @override
  void dispose() {
    _draft.removeListener(_handleDraftChanged);
    widget.requestEnded.removeListener(_handleRequestEnded);
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _handleDraftChanged() {
    for (final question in _questions) {
      final controller = _text[question.name];
      final typed = _draft.typed(question);
      if (controller != null && controller.text != typed) {
        controller.text = typed;
      }
    }
    if (_shownTab != _draft.tab) {
      _shownTab = _draft.tab;
      FocusManager.instance.primaryFocus?.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealTab());
    }
    setState(() {});
  }

  void _handleRequestEnded() {
    if (widget.requestEnded.value) _close();
  }

  void _revealTab() {
    if (!mounted) return;
    final tab = _tabKeys[_shownTab].currentContext;
    if (tab == null) return;
    Scrollable.ensureVisible(
      tab,
      alignment: 0.5,
      duration: const Duration(milliseconds: 200),
    );
  }

  void _close() {
    if (_closing || !mounted) return;
    _closing = true;
    final route = ModalRoute.of(context);
    // The user may already have started closing the sheet.
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(context);
    route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
  }

  Future<void> _reply(Future<bool> Function() send) async {
    if (_draft.sending || _closing) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final failedText = context.l10n.agentQuestionSendFailed;
    if (await send()) {
      _close();
    } else {
      showToast(failedText, type: ToastType.warning);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final question = _questions[_shownTab];
    final keyboard = media.viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        key: const ValueKey('agent-question-sheet'),
        constraints: BoxConstraints(
          maxHeight: (media.size.height * _kMaxHeightFactor - keyboard).clamp(
            0,
            double.infinity,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_questions.length > 1)
              _buildTabs(context)
            else
              const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                key: ValueKey('agent-question-body-${question.name}'),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: _buildQuestion(context, question),
              ),
            ),
            _buildActions(context),
          ],
        ),
      ),
    );
  }

  Widget _buildTabs(BuildContext context) {
    final palette = context.omniPalette;
    return SingleChildScrollView(
      key: const ValueKey('agent-question-tabs'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Row(
        children: [
          for (var index = 0; index < _questions.length; index++)
            Semantics(
              key: _tabKeys[index],
              button: true,
              selected: index == _shownTab,
              child: InkWell(
                key: ValueKey('agent-question-tab-$index'),
                onTap: () => _draft.tab = index,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: _kMinRowHeight,
                    maxWidth: 220,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: index == _shownTab ? palette.segmentTrack : null,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_draft.isAnswered(_questions[index])) ...[
                        Icon(
                          Icons.check_circle_rounded,
                          key: ValueKey('agent-question-tab-check-$index'),
                          size: 16,
                          color: palette.accentPrimary,
                          semanticLabel: context.l10n.agentQuestionAnswered,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          _questions[index].header,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: index == _shownTab
                                ? palette.textPrimary
                                : palette.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildQuestion(BuildContext context, AgentQuestion question) {
    final palette = context.omniPalette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          question.required ? '${question.text} *' : question.text,
          style: TextStyle(
            fontSize: 16,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        if (question.multiSelect) ...[
          const SizedBox(height: 4),
          Text(
            context.l10n.agentQuestionSelectMany,
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
        ],
        const SizedBox(height: 10),
        for (var index = 0; index < question.options.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _OptionRow(
              key: ValueKey('agent-question-option-$index'),
              option: question.options[index],
              multiSelect: question.multiSelect,
              selected: _draft
                  .picked(question)
                  .contains(question.options[index].value),
              onTap: _draft.sending
                  ? null
                  : () => _draft.pick(question, question.options[index]),
            ),
          ),
        if (question.acceptsText)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 4),
            child: TextField(
              key: ValueKey('agent-question-text-${question.name}'),
              controller: _text[question.name],
              enabled: !_draft.sending,
              minLines: 1,
              maxLines: 4,
              onChanged: (value) => _draft.type(question, value),
              style: TextStyle(fontSize: 14, color: palette.textPrimary),
              decoration: InputDecoration(
                hintText: context.l10n.agentQuestionTypeAnswer,
                hintStyle: TextStyle(color: palette.textTertiary),
                filled: true,
                fillColor: palette.segmentTrack,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildActions(BuildContext context) {
    final palette = context.omniPalette;
    final isLast = _shownTab == _questions.length - 1;
    final VoidCallback? onPrimary;
    if (!isLast) {
      onPrimary = _draft.sending ? null : () => _draft.tab = _shownTab + 1;
    } else {
      onPrimary = _draft.canSubmit ? () => _reply(widget.onSubmit) : null;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: [
          TextButton(
            key: const ValueKey('agent-question-dismiss'),
            onPressed: _draft.sending
                ? null
                : () => _reply(widget.onDismissRequest),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, _kMinRowHeight),
              foregroundColor: palette.textSecondary,
            ),
            child: Text(context.l10n.agentQuestionDismiss),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              key: const ValueKey('agent-question-primary'),
              onPressed: onPrimary,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, _kMinRowHeight),
                backgroundColor: palette.accentPrimary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                disabledBackgroundColor: palette.segmentTrack,
                disabledForegroundColor: palette.textTertiary,
              ),
              child: _draft.sending
                  ? SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.accentPrimary,
                      ),
                    )
                  : Text(
                      isLast
                          ? context.l10n.agentQuestionSubmit
                          : context.l10n.agentQuestionNext,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    super.key,
    required this.option,
    required this.multiSelect,
    required this.selected,
    required this.onTap,
  });

  final AgentQuestionOption option;
  final bool multiSelect;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.omniPalette;
    final recommended = _recommendedSuffix.hasMatch(option.label);
    final icon = switch ((multiSelect, selected)) {
      (true, true) => Icons.check_box_rounded,
      (true, false) => Icons.check_box_outline_blank_rounded,
      (false, true) => Icons.radio_button_checked_rounded,
      (false, false) => Icons.radio_button_unchecked_rounded,
    };
    return Semantics(
      checked: selected,
      inMutuallyExclusiveGroup: !multiSelect,
      child: Material(
        color: selected
            ? palette.accentPrimary.withValues(alpha: 0.12)
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? palette.accentPrimary : palette.borderSubtle,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _kMinRowHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: selected
                        ? palette.accentPrimary
                        : palette.textTertiary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              option.label.replaceFirst(_recommendedSuffix, ''),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: palette.textPrimary,
                              ),
                            ),
                            if (recommended) const _RecommendedTag(),
                          ],
                        ),
                        if (option.description.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            option.description,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.3,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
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

class _RecommendedTag extends StatelessWidget {
  const _RecommendedTag();

  @override
  Widget build(BuildContext context) {
    final palette = context.omniPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: palette.accentPrimary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        context.l10n.agentQuestionRecommended,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: palette.accentPrimary,
        ),
      ),
    );
  }
}
