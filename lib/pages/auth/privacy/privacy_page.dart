import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../components/common_auth_card/common_auth_card.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../legal_web_content.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AuthBackgroundScaffold(
      showBack: true,
      compactTop: true,
      topBarTitle: 'privacy.title'.tr(),
      topBarBackgroundColor: AppColors.surface,
      topBarForegroundColor: AppColors.primary,
      topBarShadow: true,
      headerBottomPadding: 0,
      sheetRadius: 0,
      expandedContent: LegalWebContent(
        url: legalUrlForLocale(
          '/privacy-policy',
          context.locale.languageCode,
        ),
      ),
      card: const SizedBox.shrink(),
    );
  }
}
