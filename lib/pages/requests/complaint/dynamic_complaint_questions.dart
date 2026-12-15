import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../components/app_input/app_input.dart';
import '../../../components/app_select/app_select_dropdown.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../models/requests/complaint/failure_report_question.dart';

class DynamicComplaintQuestions extends StatefulWidget {
  const DynamicComplaintQuestions({
    super.key,
    required this.questions,
    required this.answers,
    required this.locale,
    required this.onAnswerChanged,
  });

  final List<FailureReportQuestion> questions;
  final Map<int, String> answers;
  final String locale;
  final void Function(int questionId, String answer) onAnswerChanged;

  @override
  State<DynamicComplaintQuestions> createState() =>
      _DynamicComplaintQuestionsState();
}

class _DynamicComplaintQuestionsState extends State<DynamicComplaintQuestions> {
  final Map<int, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    _syncControllers();
  }

  @override
  void didUpdateWidget(covariant DynamicComplaintQuestions oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncControllers();
  }

  void _syncControllers() {
    final textQuestionIds = widget.questions
        .where((question) => !question.isDropdown)
        .map((question) => question.id)
        .toSet();
    for (final id in _controllers.keys.toList()) {
      if (!textQuestionIds.contains(id)) {
        _controllers.remove(id)?.dispose();
      }
    }
    for (final question in widget.questions) {
      if (question.isDropdown) continue;
      final controller = _controllers.putIfAbsent(
        question.id,
        () => TextEditingController(),
      );
      final answer = widget.answers[question.id] ?? '';
      if (controller.text != answer) controller.text = answer;
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < widget.questions.length; index++) ...[
          if (index > 0) const SizedBox(height: 16),
          _buildQuestion(widget.questions[index]),
        ],
      ],
    );
  }

  Widget _buildQuestion(FailureReportQuestion question) {
    final label = question.localizedQuestion(widget.locale);
    final required = question.isRequired;
    final field = question.isDropdown
        ? _buildDropdown(question, required)
        : _buildTextInput(question, label, required);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            style: AppTheme.english(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ).copyWith(height: 1.6),
            children: [
              TextSpan(text: label),
              if (required)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: AppColors.error),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        field,
      ],
    );
  }

  Widget _buildDropdown(FailureReportQuestion question, bool required) {
    final options = question.options
        .map(
          (option) => AppSelectOption<String>(
            value: option.value,
            label: option.localizedLabel(widget.locale),
          ),
        )
        .toList();
    final answer = widget.answers[question.id];
    return AppSelectDropdown<String>(
      key: ValueKey('question-${question.id}'),
      hint: 'complaint.select_option'.tr(),
      value: options.any((option) => option.value == answer) ? answer : null,
      options: options,
      validator: required
          ? (value) => value == null || value.trim().isEmpty
              ? 'requests.required'.tr()
              : null
          : null,
      reserveErrorSpace: false,
      onChanged: (value) => widget.onAnswerChanged(
        question.id,
        value ?? '',
      ),
    );
  }

  Widget _buildTextInput(
    FailureReportQuestion question,
    String label,
    bool required,
  ) {
    return AppInput(
      key: ValueKey('question-${question.id}'),
      controller: _controllers[question.id],
      hint: 'complaint.answer_hint'.tr(),
      validator: required
          ? (value) => value == null || value.trim().isEmpty
              ? 'requests.required'.tr()
              : null
          : null,
      reserveErrorSpace: false,
      onChanged: (value) => widget.onAnswerChanged(question.id, value),
    );
  }
}
