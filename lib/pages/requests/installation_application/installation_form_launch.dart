import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../components/app_dialog/app_dialog.dart';
import '../../../core/network/message_codes.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/router/slide_page.dart';
import '../../../data/requests/installation_application/installation_application_repository.dart';
import '../../profile/profile/profile_controller.dart';
import 'installation_application_form_page.dart';
import 'installation_request_draft.dart';
import '../../../core/router/app_navigation.dart';

bool _openingInstallationForm = false;

/// Opens the installation wizard with [productId] already selected.
///
/// FTTH and CG Router buy from the package list. CG-NET stays on wallet buy.
Future<void> openInstallationForProduct({
  required BuildContext context,
  required WidgetRef ref,
  required String serviceType,
  required String productId,
}) async {
  final id = productId.trim();
  if (id.isEmpty || _openingInstallationForm) return;
  _openingInstallationForm = true;
  try {
    if (!context.mounted) return;
    ref.read(installationRequestDraftProvider.notifier).beginForProduct(
          profile: ref.read(profileControllerProvider),
          serviceType: serviceType,
          productId: id,
        );
    final saved = await Navigator.of(context, rootNavigator: true)
        .push<InstallationApplicationSaveResult>(
      SlidePageRoute(
        builder: (_) => const InstallationApplicationFormPage(),
      ),
    );
    ref.read(installationRequestDraftProvider.notifier).reset();
    if (!context.mounted || saved == null) return;
    await showAppSuccessModal(
      context,
      title: 'common.success'.tr(),
      body: MessageCodes.featureReqKey(
        feature: 'installationApplication',
        code: saved.code,
        fallbackKey: 'installationApplication.req_submitted',
      ).tr(),
    );
    if (!context.mounted) return;
    final router = GoRouter.of(context);
    final openedFromDetail =
        GoRouterState.of(context).name == RouteNames.packageDetail;
    if (openedFromDetail) {
      router.pushReplacementNamed(
        RouteNames.servicePlaceholder,
        pathParameters: const {'id': 'installation'},
      );
      return;
    }
    router.pushNamedSafe(
      RouteNames.servicePlaceholder,
      pathParameters: const {'id': 'installation'},
    );
  } finally {
    _openingInstallationForm = false;
  }
}
