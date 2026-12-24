import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../components/app_refresh_indicator/app_refresh_indicator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../components/app_add_floating_action_button/app_add_floating_action_button.dart';
import '../../../components/page_skeletons/request_ticket_skeleton.dart';
import '../../../components/request_ticket_card/request_ticket_card.dart';
import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../core/network/network_recovery_controller.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../components/app_dialog/app_dialog.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/date_time_format.dart';
import '../../../core/network/message_codes.dart';
import '../../../core/router/app_navigation.dart';
import '../../../core/router/slide_page.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../data/requests/relocation/relocation_repository.dart';
import '../../../models/requests/relocation/relocation_request_model.dart';
import '../../home/home/bound_broadband_provider.dart';
import '../../profile/profile/profile_controller.dart';
import 'relocation_controller.dart';
import '../request_detail_page.dart';
import 'relocation_form_page.dart';

class RelocationPage extends ConsumerStatefulWidget {
  const RelocationPage({super.key});

  @override
  ConsumerState<RelocationPage> createState() => _RelocationPageState();
}

class _RelocationPageState extends ConsumerState<RelocationPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(profileControllerProvider.notifier).fetchProfile();
      ref
          .read(relocationControllerProvider.notifier)
          .fetchRequests(_currentAccountNumber());
    });
  }

  String _currentAccountNumber() {
    final boundAccount = ref.read(boundBroadbandProvider)?.account.trim();
    if (boundAccount?.isNotEmpty == true) return boundAccount!;
    return ref.read(profileControllerProvider).accountNumber.trim();
  }

  void _fetchRequestsForCurrentAccount() {
    ref
        .read(relocationControllerProvider.notifier)
        .fetchRequestsForAccount(_currentAccountNumber());
  }

  Future<void> _refresh() => ref
      .read(relocationControllerProvider.notifier)
      .fetchRequests(_currentAccountNumber());

  void _retryOfflineList() {
    armOfflineRetry(
      recovery: ref.read(networkRecoveryControllerProvider),
      key: 'relocation-list-reload',
      reload: _refresh,
      stillOffline: () => isUnreachableMessage(
        ref.read(relocationControllerProvider).errorMessage,
      ),
    );
  }

  Future<void> _openForm([RelocationRequestModel? request]) async {
    if (request == null) {
      final state = ref.read(relocationControllerProvider);
      final accountNumber = _currentAccountNumber().trim().toUpperCase();
      final hasPendingRequest = state.requests.any((item) {
        final status = _statusKey(item);
        final isPending = status == 'pending' ||
            status == 'under_review' ||
            status == 'review';
        if (!isPending) return false;

        final itemAccount = item.broadbandAccountNumber?.trim().toUpperCase();
        return itemAccount == null ||
            itemAccount.isEmpty ||
            (accountNumber.isNotEmpty && itemAccount == accountNumber);
      });
      if (hasPendingRequest) {
        await showAppFailureModal(
          context,
          title: 'common.warning'.tr(),
          body: 'relocation.already_exists'.tr(),
          buttonLabel: 'common.close'.tr(),
        );
        return;
      }
    }

    final result = await AppNavigation.pushRoute<RelocationSaveResult>(
      context,
      SlidePageRoute<RelocationSaveResult>(
        builder: (_) => RelocationFormPage(request: request),
      ),
      target: 'relocation-form',
    );

    if (!mounted || result == null) return;

    await showAppSuccessModal(
      context,
      title: 'common.success'.tr(),
      body: MessageCodes.featureReqKey(
        feature: 'relocation',
        code: result.code,
        fallbackKey: request == null
            ? 'relocation.submit_success_body'
            : 'relocation.update_success',
      ).tr(),
    );
  }

  Future<void> _confirmAction({
    required RelocationRequestModel request,
  }) async {
    final confirmed = await showAppConfirmModal(
      context,
      title: 'common.cancel_ask'.tr(),
      body: 'relocation.cancel_confirm'.tr(),
      confirmLabel: 'common.confirm'.tr(),
      cancelLabel: 'common.no'.tr(),
    );
    if (confirmed != true) return;

    final controller = ref.read(relocationControllerProvider.notifier);
    String? code;
    while (mounted) {
      code = await LoadingHelper.runWithLoading(
        () => controller.cancelRequest(request.id),
      );
      if (!mounted) return;
      if (code != null) break;
      final state = ref.read(relocationControllerProvider);
      if (isUnreachableMessage(state.errorMessage)) {
        await showOfflineModal(context);
        return;
      }
      if (isServerUnavailableMessage(state.errorMessage)) {
        final retry = await showServerUnavailableModal(context);
        if (!retry || !mounted) return;
        continue;
      }
      await showAppFailureModal(
        context,
        title: 'common.error'.tr(),
        body: _localizedError(state.errorMessage),
      );
      return;
    }
    if (!mounted || code == null) return;

    await showAppSuccessModal(
      context,
      title: 'common.success'.tr(),
      body: MessageCodes.featureReqKey(
        feature: 'relocation',
        code: code,
        fallbackKey: 'relocation.req_cancelled',
      ).tr(),
    );
  }

  String _localizedError(String? message) {
    if (message == null) return 'common.error'.tr();
    if (MessageCodes.isKnown(message)) {
      return MessageCodes.locKey(message).tr();
    }
    if (message.startsWith('relocation.') ||
        message.startsWith('api.') ||
        message.startsWith('common.')) {
      return message.tr();
    }
    return message;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(profileControllerProvider, (_, __) {
      _fetchRequestsForCurrentAccount();
    });
    ref.listen(boundBroadbandProvider, (_, __) {
      _fetchRequestsForCurrentAccount();
    });

    final state = ref.watch(relocationControllerProvider);

    return AppCurvedScaffold(
      title: Text(
        'home.service_alerts'.tr(),
        style: AppTheme.topBarTitle(),
      ),
      showBack: true,
      floatingActionButton:
          AppAddFloatingActionButton(onPressed: () => _openForm()),
      body: AppRefreshIndicator(
        recoveryKey: 'relocation-list',
        onRefresh: _refresh,
        child: _buildBody(state),
      ),
    );
  }

  Widget _buildBody(RelocationState state) {
    if (state.status == RelocationStatus.loading && state.requests.isEmpty) {
      return const RequestTicketListSkeleton();
    }

    if (state.status == RelocationStatus.error && state.requests.isEmpty) {
      if (isUnreachableMessage(state.errorMessage)) {
        return OfflineEmptyState(onRetry: _retryOfflineList);
      }
      if (isServerUnavailableMessage(state.errorMessage)) {
        return ServerUnavailableEmptyState(
          recoveryKey: 'relocation-list',
          onRetry: _refresh,
        );
      }
      return ListView(
        padding: const EdgeInsets.all(AppStyle.spaceLg),
        children: [
          AppCard(
            borderRadius: AppStyle.borderRadiusListCard,
            child: Column(
              children: [
                Text(
                  _localizedError(state.errorMessage),
                  textAlign: TextAlign.center,
                  style: AppTheme.body(color: AppColors.textMuted),
                ),
                const SizedBox(height: AppStyle.spaceMd),
                TextButton(
                  onPressed: _refresh,
                  child: Text('common.retry'.tr()),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (state.requests.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppStyle.spaceLg),
        children: [
          AppCard(
            elevated: false,
            bordered: false,
            borderRadius: AppStyle.borderRadiusListCard,
            padding: const EdgeInsets.all(AppStyle.spaceXxl),
            child: Column(
              children: [
                ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    Color(0xFF1B4EF5),
                    BlendMode.srcIn,
                  ),
                  child: Image.asset(
                    'assets/images/services/relocation.png',
                    width: 36,
                    height: 36,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
                const SizedBox(height: AppStyle.spaceMd),
                Text(
                  'relocation.no_requests'.tr(),
                  style: AppTheme.sectionTitle(color: AppColors.primary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppStyle.spaceXs),
                Text(
                  'relocation.no_requests_desc'.tr(),
                  textAlign: TextAlign.center,
                  style: AppTheme.bodySecondary(),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final hasError = state.status == RelocationStatus.error &&
        state.errorMessage != null &&
        !isUnreachableMessage(state.errorMessage) &&
        !isServerUnavailableMessage(state.errorMessage);
    final underReview = state.requests
        .where((request) =>
            _statusKey(request) == 'pending' ||
            _statusKey(request) == 'under_review')
        .toList();
    final approved = state.requests
        .where((request) => _statusKey(request) == 'approved')
        .toList();
    final closed = state.requests
        .where((request) =>
            _statusKey(request) == 'cancelled' ||
            _statusKey(request) == 'rejected')
        .toList();
    const knownStatuses = {
      'pending',
      'under_review',
      'approved',
      'cancelled',
      'rejected',
    };
    final otherStatuses = state.requests
        .where((request) => !knownStatuses.contains(_statusKey(request)))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppStyle.spaceLg,
        AppStyle.spaceLg,
        AppStyle.spaceLg,
        AppStyle.listPaddingAboveFab,
      ),
      children: [
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(bottom: AppStyle.spaceMd),
            child: AppCard(
              borderRadius: AppStyle.borderRadiusListCard,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _localizedError(state.errorMessage),
                      style: AppTheme.body(color: AppColors.error),
                    ),
                  ),
                  TextButton(
                    onPressed: _refresh,
                    child: Text('common.retry'.tr()),
                  ),
                ],
              ),
            ),
          ),
        ..._relocationCards(
          [...underReview, ...approved, ...closed, ...otherStatuses],
          (request) => _RelocationRequestCard(
            request: request,
            onEdit: () => _openForm(request),
            onCancel: () => _confirmAction(request: request),
          ),
        ),
      ],
    );
  }
}

String _statusKey(RelocationRequestModel request) => request.status
    .toLowerCase()
    .trim()
    .replaceAll(' ', '_')
    .replaceAll('-', '_');

bool _canManageRequest(RelocationRequestModel request) {
  final status = _statusKey(request);
  return status == 'pending' || status == 'under_review' || status == 'review';
}

List<Widget> _relocationCards(
  List<RelocationRequestModel> requests,
  Widget Function(RelocationRequestModel request) cardFor,
) {
  return [
    for (var index = 0; index < requests.length; index++) ...[
      cardFor(requests[index]),
      if (index != requests.length - 1) const SizedBox(height: 2),
    ],
  ];
}

class _RelocationRequestCard extends StatefulWidget {
  const _RelocationRequestCard({
    required this.request,
    required this.onEdit,
    required this.onCancel,
  });

  final RelocationRequestModel request;
  final VoidCallback onEdit;
  final VoidCallback onCancel;

  @override
  State<_RelocationRequestCard> createState() => _RelocationRequestCardState();
}

class _RelocationRequestCardState extends State<_RelocationRequestCard> {
  bool get _canManage {
    return _canManageRequest(widget.request);
  }

  Color get _statusColor {
    switch (_statusKey(widget.request)) {
      case 'pending':
      case 'under_review':
        return AppColors.warning;
      case 'approved':
        return AppColors.success;
      case 'cancelled':
      case 'rejected':
        return AppColors.error;
      default:
        return AppColors.textMuted;
    }
  }

  String get _statusLabel {
    switch (_statusKey(widget.request)) {
      case 'pending':
      case 'under_review':
        return 'requests.status_under_review'.tr();
      case 'approved':
        return 'requests.status_approved'.tr();
      case 'cancelled':
        return 'requests.status_cancelled'.tr();
      case 'rejected':
        return 'requests.status_rejected'.tr();
      default:
        return widget.request.status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final createdAt = request.createdAt == null
        ? null
        : formatDate(request.createdAt!.toUtc().toIso8601String());
    final preferredDate = request.preferredDate == null
        ? null
        : formatDate(
            request.preferredDate!.toIso8601String().split('T').first,
          );

    return RequestTicketCard(
      statusLabel: _statusLabel,
      statusColor: _statusColor,
      ticketNumber: request.ticketNumber,
      subject: 'relocation.title'.tr(),
      createdAt: createdAt,
      onEdit: _canManage ? widget.onEdit : null,
      onCancel: _canManage ? widget.onCancel : null,
      cancelTooltip: 'relocation.cancel_action'.tr(),
      onOpen: () => openRequestDetail(
        context,
        title: 'relocation.title'.tr(),
        statusLabel: _statusLabel,
        statusColor: _statusColor,
        ticketNumber: request.ticketNumber,
        createdAt: createdAt,
        nearestLocation: request.locationDescription,
        latitude: request.latitude,
        longitude: request.longitude,
        lines: [
          RequestDetailLine(
            label: 'requests.broadband_account'.tr(),
            value: request.broadbandAccountNumber ?? '',
          ),
          RequestDetailLine(
            label: 'requests.contact_name'.tr(),
            value: request.contactName,
          ),
          RequestDetailLine(
            label: 'requests.phone'.tr(),
            value: request.contactPhone,
          ),
          RequestDetailLine(
            label: 'relocation.current_address'.tr(),
            value: request.currentAddress,
          ),
          RequestDetailLine(
            label: 'relocation.new_address'.tr(),
            value: request.newAddress,
          ),
          RequestDetailLine(
            label: 'relocation.preferred_date'.tr(),
            value: preferredDate ?? '',
          ),
          RequestDetailLine(
            label: 'requests.note'.tr(),
            value: request.details ?? '',
          ),
        ],
      ),
    );
  }
}
