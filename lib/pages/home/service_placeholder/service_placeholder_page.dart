import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/empty_state/empty_state.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../history/service_history_page.dart';
import '../pay_bill/pay_bill_page.dart';
import '../../requests/change_plan/change_plan_page.dart';
import '../../requests/change_wifi_password/change_wifi_password_page.dart';
import '../../requests/installation_application/installation_application_page.dart';
import '../../requests/relocation/relocation_page.dart';
import '../../requests/complaint/complaint_page.dart';
import '../show_room/show_room_page.dart';

/// Shared empty template for all Home services (until real screens exist).
class ServicePlaceholderPage extends StatelessWidget {
  const ServicePlaceholderPage({
    super.key,
    required this.serviceId,
  });

  final String serviceId;

  static String titleForId(String id) {
    switch (id) {
      case 'pay_bill':
        return 'home.service_pay'.tr();
      case 'check_bill':
        return 'home.service_check'.tr();
      case 'history':
        return 'home.service_history'.tr();
      case 'installation':
        return 'home.service_packages'.tr();
      case 'complaint':
        return 'home.service_support'.tr();
      case 'relocation':
        return 'home.service_alerts'.tr();
      case 'show_room':
      case 'check_cpe':
        return 'home.service_show_room'.tr();
      case 'change_plan':
        return 'home.service_change_plan'.tr();
      case 'change_wifi':
        return 'home.service_change_wifi'.tr();
      default:
        return 'home.services'.tr();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (serviceId == 'change_plan') {
      return const ChangePlanPage();
    }
    if (serviceId == 'change_wifi') {
      return const ChangeWifiPasswordPage();
    }
    if (serviceId == 'installation') {
      return const InstallationApplicationPage();
    }
    if (serviceId == 'relocation') {
      return const RelocationPage();
    }
    if (serviceId == 'complaint' || serviceId == 'failure_report') {
      return const ComplaintPage();
    }
    if (serviceId == 'show_room' || serviceId == 'check_cpe') {
      return const ShowRoomPage();
    }
    if (serviceId == 'pay_bill') {
      return const PayBillPage();
    }
    if (serviceId == 'history' || serviceId == 'check_bill') {
      return const ServiceHistoryPage();
    }

    final title = titleForId(serviceId);

    return AppCurvedScaffold(
      title: Text(title),
      showBack: true,
      body: Padding(
        padding: AppStyle.pagePaddingH,
        child: EmptyState(
          icon: LucideIcons.inbox,
          title: title,
          message: 'home.service_placeholder_body'.tr(),
        ),
      ),
    );
  }
}
