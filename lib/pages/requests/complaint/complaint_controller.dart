import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../data/requests/complaint/complaint_repository.dart';
import '../../../models/requests/complaint/complaint_model.dart';
import '../../../models/requests/complaint/failure_report_question.dart';

enum ComplaintStatus { initial, loading, success, error }

class ComplaintState {
  const ComplaintState({
    this.status = ComplaintStatus.initial,
    this.reports = const [],
    this.errorMessage,
    this.isSubmitting = false,
  });

  final ComplaintStatus status;
  final List<ComplaintModel> reports;
  final String? errorMessage;
  final bool isSubmitting;

  ComplaintState copyWith({
    ComplaintStatus? status,
    List<ComplaintModel>? reports,
    String? errorMessage,
    bool? isSubmitting,
  }) {
    return ComplaintState(
      status: status ?? this.status,
      reports: reports ?? this.reports,
      errorMessage: errorMessage,
      isSubmitting: isSubmitting ?? this.isSubmitting,
    );
  }
}

class ComplaintController extends StateNotifier<ComplaintState> {
  ComplaintController(this._repository) : super(const ComplaintState());

  final ComplaintRepository _repository;
  int _fetchSequence = 0;
  String? _lastFetchAccount;
  bool _hasFetchedAccount = false;

  Future<void> fetchComplaints({String? accountNumber}) async {
    final sequence = ++_fetchSequence;
    final accountKey = _accountKey(accountNumber);
    final accountChanged =
        _hasFetchedAccount && _lastFetchAccount != accountKey;
    _hasFetchedAccount = true;
    _lastFetchAccount = accountKey;
    final showLoading = accountChanged ||
        state.status == ComplaintStatus.initial ||
        (state.status == ComplaintStatus.error && state.reports.isEmpty);
    final cached = _repository.readCachedComplaints();
    final cachedReports =
        cached == null ? null : _forAccount(cached, accountNumber);
    if (showLoading && cachedReports != null) {
      state = state.copyWith(
        status: ComplaintStatus.success,
        reports: cachedReports,
        errorMessage: null,
      );
    } else if (showLoading) {
      state = state.copyWith(
        status: ComplaintStatus.loading,
        reports: accountChanged ? const [] : null,
        errorMessage: null,
      );
    }
    try {
      final items = await _repository.fetchComplaints();
      if (sequence != _fetchSequence) return;
      final reports = _forAccount(items, accountNumber);
      state = state.copyWith(
        status: ComplaintStatus.success,
        reports: reports,
        errorMessage: null,
      );
    } catch (error) {
      if (sequence != _fetchSequence) return;
      state = state.copyWith(
        status: ComplaintStatus.error,
        errorMessage:
            error is ApiException ? storedApiMessage(error) : error.toString(),
      );
    }
  }

  List<ComplaintModel> _forAccount(
    List<ComplaintModel> items,
    String? accountNumber,
  ) {
    final normalizedAccount = accountNumber?.trim().toUpperCase();
    if (normalizedAccount == null || normalizedAccount.isEmpty) return items;
    return items
        .where(
          (report) =>
              report.broadbandAccountNumber?.trim().toUpperCase() ==
              normalizedAccount,
        )
        .toList();
  }

  String? _accountKey(String? accountNumber) {
    final normalized = accountNumber?.trim().toUpperCase();
    if (normalized == null || normalized.isEmpty) return null;
    return normalized;
  }

  Future<ComplaintCancelResult?> cancelComplaint(
    ComplaintModel item,
  ) async {
    try {
      final result = await _repository.cancelComplaint(item);
      state = state.copyWith(
        reports: [
          for (final report in state.reports)
            if (report.id == item.id)
              report.copyWith(status: 'cancelled')
            else
              report,
        ],
      );
      await fetchComplaints(
        accountNumber: item.broadbandAccountNumber,
      );
      return result;
    } on ApiException catch (error) {
      state = state.copyWith(
        errorMessage: storedApiMessage(error),
      );
      return null;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return null;
    }
  }

  void applyRemoteStatus(String id, String status) {
    if (id.isEmpty) return;
    state = state.copyWith(
      reports: [
        for (final report in state.reports)
          if (report.id == id) report.copyWith(status: status) else report,
      ],
    );
  }

  Future<ComplaintSaveResult?> submitComplaint({
    required String broadbandAccount,
    required String complaintType,
    required String description,
    required String contactName,
    required String contactPhone,
    required int userId,
    List<ComplaintPhotoModel> photos = const [],
    List<FailureReportCustomAnswer> customAnswers = const [],
    String? reportId,
  }) async {
    state = state.copyWith(
      isSubmitting: true,
      errorMessage: null,
    );

    final editing = reportId != null && reportId.isNotEmpty;
    final hasPending = !editing &&
        state.reports.any((r) {
          final status = r.status.toLowerCase().trim();

          final isPending = status == 'under_review' ||
              status == 'pending' ||
              status == 'under review' ||
              status == 'review';

          final isSameAccount = (r.broadbandAccountNumber ?? '').trim() ==
              broadbandAccount.trim();

          return isPending && isSameAccount;
        });

    if (hasPending) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'complaint.already_exists',
      );
      return null;
    }

    final model = ComplaintModel(
      id: reportId ?? '',
      userId: userId,
      broadbandAccountNumber: broadbandAccount,
      complaintType: complaintType,
      description: description,
      contactName: contactName,
      contactPhone: contactPhone,
      photos: photos,
      customAnswers: customAnswers,
    );

    try {
      final saved = editing
          ? await _repository.updateComplaint(model)
          : await _repository.submitComplaint(model);
      final savedModel = saved.report;
      final reports = [...state.reports];
      final savedIndex = reports.indexWhere(
        (report) => report.id.isNotEmpty && report.id == savedModel.id,
      );
      if (savedIndex == -1) {
        reports.insert(0, savedModel);
      } else {
        reports[savedIndex] = savedModel;
      }

      state = state.copyWith(
        isSubmitting: false,
        errorMessage: null,
        reports: reports,
      );

      return saved;
    } on ApiException catch (e) {
      final detail = (e.detail ?? e.code ?? e.messageKey).toLowerCase();

      final isDuplicate = detail.contains('already under review') ||
          detail.contains('already exist') ||
          detail.contains('under_review') ||
          detail.contains('under review');

      if (isDuplicate) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: 'complaint.already_exists',
        );
        return null;
      }

      state = state.copyWith(
        isSubmitting: false,
        errorMessage: storedApiMessage(e),
      );
      rethrow;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: e.toString(),
      );
      rethrow;
    }
  }
}

final complaintControllerProvider =
    StateNotifierProvider<ComplaintController, ComplaintState>((ref) {
  return ComplaintController(
    ref.watch(complaintRepositoryProvider),
  );
});
