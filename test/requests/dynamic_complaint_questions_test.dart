import 'package:cg_net_mobile/models/requests/complaint/failure_report_question.dart';
import 'package:cg_net_mobile/pages/requests/complaint/dynamic_complaint_questions.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('required dynamic answer is validated before submission',
      (tester) async {
    final formKey = GlobalKey<FormState>();
    final question = FailureReportQuestion.fromJson({
      'id': 42,
      'failure_type': null,
      'question_en': 'Router serial number',
      'question_my': 'Router serial number',
      'question_zh': '路由器序列号',
      'field_type': 'text',
      'options': null,
      'is_required': true,
      'sort_order': 0,
    });

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('my'), Locale('zh')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        startLocale: const Locale('en'),
        child: Builder(
          builder: (context) => MaterialApp(
            home: Scaffold(
              body: Form(
                key: formKey,
                child: DynamicComplaintQuestions(
                  questions: [question],
                  answers: const {},
                  locale: context.locale.languageCode,
                  onAnswerChanged: (_, __) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(formKey.currentState!.validate(), isFalse);
  });
}
