import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../components/account_number_row/account_number_row.dart';
import '../../../components/app_photo_picker/app_photo_picker.dart';
import '../../../components/app_date_picker/app_compact_date_picker.dart';
import '../../../components/app_button/app_button.dart';
import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/app_input/app_input.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/api_field_error.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../core/utils/max_length_limiter.dart';
import '../../../core/utils/phone_number.dart';
import '../../../data/requests/relocation/relocation_repository.dart';
import '../../../models/requests/relocation/relocation_request_model.dart';
import '../../../models/user_model/user_model.dart';
import '../../profile/profile/profile_controller.dart';
import '../installation_application/installation_current_location.dart';
import '../installation_application/installation_request_draft.dart';
import 'relocation_controller.dart';
import 'relocation_location_fields.dart';

class RelocationFormPage extends ConsumerStatefulWidget {
  const RelocationFormPage({super.key, this.request});

  final RelocationRequestModel? request;

  @override
  ConsumerState<RelocationFormPage> createState() => _RelocationFormPageState();
}

class _RelocationFormPageState extends ConsumerState<RelocationFormPage>
    with ApiFieldErrorsMixin<RelocationFormPage> {
  final _contactNameFieldKey = GlobalKey<FormFieldState<String>>();
  final _phoneFieldKey = GlobalKey<FormFieldState<String>>();
  final _newAddressFieldKey = GlobalKey<FormFieldState<String>>();
  final _preferredDateFieldKey = GlobalKey<FormFieldState<String>>();
  final _detailsFieldKey = GlobalKey<FormFieldState<String>>();
  final _accountFieldKey = GlobalKey<FormFieldState<String>>();
  final _currentAddressFieldKey = GlobalKey<FormFieldState<String>>();
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _accountController;
  late final TextEditingController _currentAddressController;
  late final TextEditingController _newAddressController;
  late final TextEditingController _contactNameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _detailsController;
  late final TextEditingController _preferredDateController;

  DateTime? _preferredDate;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;
  bool _submitting = false;
  bool _locationBlocksSubmit = false;
  String? _accountGapError;
  String? _addressGapError;
  RelocationLocationValue? _location;
  final ImagePicker _imagePicker = ImagePicker();
  final List<XFile> _selectedPhotos = [];

  @override
  void initState() {
    super.initState();
    final profile = ref.read(profileControllerProvider);
    final request = widget.request;
    _accountController = TextEditingController(
      text: request == null
          ? profile.accountNumber
          : request.broadbandAccountNumber ?? '',
    );
    _currentAddressController = TextEditingController(
      text: request == null ? profile.address : request.currentAddress,
    );
    _newAddressController =
        TextEditingController(text: request?.newAddress ?? '');
    _contactNameController =
        TextEditingController(text: request?.contactName ?? '');
    if ((_contactNameController.text.isEmpty ||
            _contactNameController.text == 'Customer') &&
        profile.fullName.isNotEmpty) {
      _contactNameController.text = profile.fullName;
    }
    _phoneController = TextEditingController(
        text: request?.contactPhone ?? profile.displayPhone);
    _detailsController = TextEditingController(text: request?.details ?? '');
    _preferredDate = request?.preferredDate;
    _preferredDateController = TextEditingController();
    if (request?.latitude != null && request?.longitude != null) {
      final source = request!.locationSource == 'custom'
          ? InstallationLocationSource.custom
          : InstallationLocationSource.current;
      _location = RelocationLocationValue(
        latitude: request.latitude!,
        longitude: request.longitude!,
        source: source,
        accuracyMeters: request.accuracyMeters,
        capturedAt: request.capturedAt,
        description: request.locationDescription,
      );
    }
    if (request != null) {
      _selectedPhotos.addAll(
        request.photos
            .map((photo) =>
                (photo['image_url'] ?? photo['url'] ?? photo['path'])
                    ?.toString())
            .whereType<String>()
            .where((path) => path.trim().isNotEmpty)
            .take(1)
            .map(XFile.new),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final preferredDate = _preferredDate;
    if (preferredDate != null) {
      _preferredDateController.text =
          DateFormat('yyyy/MM/dd').format(preferredDate);
    }
  }

  @override
  void dispose() {
    _accountController.dispose();
    _currentAddressController.dispose();
    _newAddressController.dispose();
    _contactNameController.dispose();
    _phoneController.dispose();
    _detailsController.dispose();
    _preferredDateController.dispose();
    super.dispose();
  }

  Future<void> _selectPreferredDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initialDate =
        _preferredDate == null || _preferredDate!.isBefore(today)
            ? today
            : _preferredDate!;
    final picked = await showAppCompactDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: today,
      lastDate: DateTime(today.year + 5),
    );

    if (picked != null && mounted) {
      setState(() => _preferredDate = picked);
      _preferredDateController.text = DateFormat('yyyy/MM/dd').format(picked);
      clearApiFieldError(
        'preferred_date',
        key: _preferredDateFieldKey,
      );
    }
  }

  void _clearPreferredDate() {
    setState(() {
      _preferredDate = null;
      _preferredDateController.clear();
    });
    clearApiFieldError('preferred_date', key: _preferredDateFieldKey);
  }

  Future<void> _pickRelocationPhoto() async {
    if (_selectedPhotos.isNotEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        padding: const EdgeInsets.all(AppStyle.spaceLg),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading:
                    const Icon(LucideIcons.camera, color: AppColors.primary),
                title: Text(context.tr('Camera') != 'Camera'
                    ? context.tr('Camera')
                    : 'Camera'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              ListTile(
                leading:
                    const Icon(LucideIcons.image, color: AppColors.primary),
                title: Text(context.tr('Gallery') != 'Gallery'
                    ? context.tr('Gallery')
                    : 'Gallery'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;

    final photo = await _imagePicker.pickImage(
      source: source,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );
    if (photo == null || !mounted) return;
    setState(() {
      _selectedPhotos
        ..clear()
        ..add(photo);
    });
  }

  void _removeRelocationPhoto(int index) {
    setState(() => _selectedPhotos.removeAt(index));
  }

  Future<void> _submit() async {
    if (_submitting || _locationBlocksSubmit) return;
    final profile = ref.read(profileControllerProvider);
    final accountGap = profile.accountNumber.isNotEmpty
        ? _accountError(_accountController.text)
        : null;
    final addressGap = profile.address.isNotEmpty
        ? _currentAddressError(_currentAddressController.text)
        : null;
    final formOk = _formKey.currentState!.validate();
    if (!formOk || accountGap != null || addressGap != null) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
        _accountGapError = accountGap;
        _addressGapError = addressGap;
      });
      return;
    }
    setState(() {
      _submitting = true;
      _accountGapError = null;
      _addressGapError = null;
    });

    final location = _location;
    final request = RelocationRequestModel(
      id: widget.request?.id ?? '',
      userId: widget.request?.userId ?? int.tryParse(profile.id) ?? 0,
      broadbandAccountNumber: _accountController.text.trim().isEmpty
          ? null
          : _accountController.text.trim(),
      currentAddress: _currentAddressController.text.trim(),
      newAddress: _newAddressController.text.trim(),
      preferredDate: _preferredDate,
      contactName: _contactNameController.text.trim(),
      contactPhone: _phoneController.text.trim(),
      details: _detailsController.text.trim().isEmpty
          ? null
          : _detailsController.text.trim(),
      latitude: location?.latitude,
      longitude: location?.longitude,
      accuracyMeters: location?.accuracyMeters,
      capturedAt: location?.capturedAt,
      locationSource: location?.source.name,
      locationDescription: location == null
          ? null
          : installationLocationLabelForSubmit(location.description ?? ''),
      photos:
          _selectedPhotos.map((photo) => {'image_url': photo.path}).toList(),
      status: widget.request?.status ?? 'under_review',
    );

    try {
      final savedRequest = await LoadingHelper.runWithLoading(
        () => ref
            .read(relocationControllerProvider.notifier)
            .saveRequest(request),
      );
      if (savedRequest != null && mounted) {
        Navigator.of(context).pop<RelocationSaveResult>(savedRequest);
      }
    } catch (error) {
      if (!mounted) return;
      final profile = ref.read(profileControllerProvider);
      final handledInline = handleApiError(
        error,
        fields: {
          'contact_name': _contactNameFieldKey,
          'contact_phone': _phoneFieldKey,
          'new_address': _newAddressFieldKey,
          'preferred_date': _preferredDateFieldKey,
          'details': _detailsFieldKey,
          if (profile.accountNumber.isEmpty)
            'broadband_account_number': _accountFieldKey,
          if (profile.address.isEmpty)
            'current_address': _currentAddressFieldKey,
        },
      );
      if (!handledInline &&
          await showApiErrorModal(context, error) &&
          mounted) {
        await _submit();
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileControllerProvider);
    final state = ref.watch(relocationControllerProvider);
    if (profile.accountNumber.isNotEmpty &&
        _accountController.text != profile.accountNumber &&
        widget.request == null) {
      _accountController.text = profile.accountNumber;
    }
    if (profile.address.isNotEmpty &&
        _currentAddressController.text != profile.address &&
        widget.request == null) {
      _currentAddressController.text = profile.address;
    }

    final errorMessage = state.errorMessage;
    final isSubmitting = state.isSubmitting || _submitting;
    final barTitle = widget.request == null
        ? 'relocation.new_request'.tr()
        : 'relocation.edit_request'.tr();
    return AppCurvedScaffold(
      title: Text(
        barTitle,
        style: AppTheme.topBarTitle(),
      ),
      showBack: true,
      body: Column(
        children: [
          Expanded(
            child: Container(
              color: AppColors.background,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Form(
                  key: _formKey,
                  autovalidateMode: _autovalidateMode,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppCard(
                        elevated: false,
                        bordered: false,
                        borderRadius: AppStyle.borderRadiusListCard,
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Transform.translate(
                                  offset: const Offset(0, -1),
                                  child: Image.asset(
                                    'assets/images/services/info.png',
                                    width: 23,
                                    height: 23,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.high,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'relocation.form_desc'.tr(),
                                    style: AppTheme.body(
                                      weight: FontWeight.w600,
                                    ).copyWith(
                                      fontSize: 13,
                                      height: 22 / 13,
                                      leadingDistribution:
                                          TextLeadingDistribution.even,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _accountAndAddress(profile),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            width: 3,
                            height: 14,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'relocation.move_title'.tr(),
                              style: AppTheme.body(weight: FontWeight.w700)
                                  .copyWith(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      AppCard(
                        elevated: false,
                        bordered: false,
                        borderRadius: AppStyle.borderRadiusListCard,
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppInput(
                              controller: _contactNameController,
                              formFieldKey: _contactNameFieldKey,
                              label: '${'requests.contact_name'.tr()} *',
                              hint: 'requests.contact_name_hint'.tr(),
                              prefixIcon: LucideIcons.user,
                              maxLength: 30,
                              inputFormatters: [maxLengthLimiter(30)],
                              validator: (value) =>
                                  _requiredMaxLengthField(
                                    value,
                                    30,
                                    'requests.contact_name',
                                  ) ??
                                  apiFieldError('contact_name'),
                              onChanged: (_) => clearApiFieldError(
                                'contact_name',
                                key: _contactNameFieldKey,
                              ),
                            ),
                            const SizedBox(height: AppStyle.spaceXs),
                            AppInput(
                              controller: _phoneController,
                              formFieldKey: _phoneFieldKey,
                              label: '${'requests.phone'.tr()} *',
                              hint: 'requests.phone_hint'.tr(),
                              keyboardType: TextInputType.phone,
                              suffixIcon: LucideIcons.phone,
                              maxLength: 16,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                maxLengthLimiter(16),
                              ],
                              validator: _phoneError,
                              onChanged: (_) {
                                clearApiFieldError(
                                  'contact_phone',
                                  key: _phoneFieldKey,
                                );
                                _phoneFieldKey.currentState?.validate();
                              },
                            ),
                            const SizedBox(height: AppStyle.spaceXs),
                            AppInput(
                              controller: _newAddressController,
                              formFieldKey: _newAddressFieldKey,
                              label: '${'relocation.new_address'.tr()} *',
                              hint: 'relocation.new_address_hint'.tr(),
                              prefixIcon: LucideIcons.map_pin,
                              maxLines: 2,
                              maxLength: 255,
                              inputFormatters: [maxLengthLimiter(255)],
                              validator: _newAddressError,
                              onChanged: (_) => clearApiFieldError(
                                'new_address',
                                key: _newAddressFieldKey,
                              ),
                            ),
                            const SizedBox(height: AppStyle.spaceLg),
                            RelocationLocationFields(
                              initial: _location,
                              onChanged: (value) =>
                                  setState(() => _location = value),
                              onBlocksSubmitChanged: (blocks) {
                                if (_locationBlocksSubmit == blocks) return;
                                setState(() => _locationBlocksSubmit = blocks);
                              },
                            ),
                            const SizedBox(height: AppStyle.spaceXs),
                            AppInput(
                              controller: _preferredDateController,
                              formFieldKey: _preferredDateFieldKey,
                              label: 'relocation.preferred_date'.tr(),
                              hint: 'requests.choose_date'.tr(),
                              readOnly: true,
                              onTap: _selectPreferredDate,
                              validator: (_) => apiFieldError('preferred_date'),
                              suffix: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_preferredDate != null)
                                    AppInput.iconChip(
                                      icon: LucideIcons.x,
                                      onTap: _clearPreferredDate,
                                    ),
                                  AppInput.iconChip(
                                    icon: LucideIcons.calendar_days,
                                    onTap: _selectPreferredDate,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppStyle.spaceXs),
                            AppInput(
                              controller: _detailsController,
                              formFieldKey: _detailsFieldKey,
                              label: 'requests.note'.tr(),
                              hint: 'requests.note_hint'.tr(),
                              prefixIcon: LucideIcons.notebook_pen,
                              maxLines: 2,
                              maxLength: 255,
                              inputFormatters: [maxLengthLimiter(255)],
                              validator: _detailsError,
                              onChanged: (_) => clearApiFieldError(
                                'details',
                                key: _detailsFieldKey,
                              ),
                            ),
                            const SizedBox(height: AppStyle.spaceXs),
                            AppPhotoPicker(
                              selectedPhotos: _selectedPhotos,
                              maxPhotos: 1,
                              showCounter: false,
                              label: 'requests.upload_photo'.tr(),
                              onPickImage: _pickRelocationPhoto,
                              onRemovePhoto: _removeRelocationPhoto,
                            ),
                            if (errorMessage != null &&
                                !isUnreachableMessage(errorMessage)) ...[
                              const SizedBox(height: AppStyle.spaceXs),
                              Text(
                                _localizedError(errorMessage),
                                style: AppTheme.fieldError(),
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
          Container(
            color: AppColors.background,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: AppButton(
                    label: 'common.submit'.tr(),
                    onPressed: (isSubmitting || _locationBlocksSubmit)
                        ? null
                        : _submit,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _accountAndAddress(UserProfileModel profile) {
    final accountLocked = profile.accountNumber.isNotEmpty;
    final addressLocked = profile.address.isNotEmpty;
    final accountLabel = 'requests.broadband_account'.tr();
    final addressLabel = 'relocation.current_address'.tr();

    final accountInput = AppInput(
      controller: _accountController,
      formFieldKey: _accountFieldKey,
      label: '$accountLabel *',
      readOnly: accountLocked,
      enabled: !accountLocked,
      prefixIcon: LucideIcons.id_card,
      validator: _accountError,
      onChanged: (_) => clearApiFieldError(
        'broadband_account_number',
        key: _accountFieldKey,
      ),
    );
    final addressInput = AppInput(
      controller: _currentAddressController,
      formFieldKey: _currentAddressFieldKey,
      label: '$addressLabel *',
      readOnly: addressLocked,
      enabled: !addressLocked,
      prefixIcon: LucideIcons.map_pin,
      validator: _currentAddressError,
      onChanged: (_) => clearApiFieldError(
        'current_address',
        key: _currentAddressFieldKey,
      ),
    );

    final accountRow = AccountNumberRow(
      label: accountLabel,
      value: _accountController.text,
      error: _accountGapError,
    );

    if (accountLocked && addressLocked) {
      return Column(
        children: [
          accountRow,
          const SizedBox(height: AppStyle.spaceLg),
          _lockedBox(
            _lockedLine(
              LucideIcons.map_pin,
              addressLabel,
              _currentAddressController.text,
              error: _addressGapError,
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        if (accountLocked) accountRow else accountInput,
        const SizedBox(height: AppStyle.spaceLg),
        if (addressLocked)
          _lockedBox(
            _lockedLine(
              LucideIcons.map_pin,
              addressLabel,
              _currentAddressController.text,
              error: _addressGapError,
            ),
          )
        else
          addressInput,
      ],
    );
  }

  Widget _lockedBox(Widget child) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }

  Widget _lockedLine(
    IconData icon,
    String label,
    String value, {
    String? error,
    Color valueColor = AppColors.textPrimary,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  height: 1.3,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: valueColor,
                ),
              ),
              if (error != null && error.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(error, style: AppTheme.fieldError()),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _localizedError(String message) {
    if (message.startsWith('relocation.') ||
        message.startsWith('api.') ||
        message.startsWith('common.')) {
      return message.tr();
    }
    return message;
  }

  String _requiredMessage(String fieldKey) {
    return 'requests.required_field'.tr(namedArgs: {'field': fieldKey.tr()});
  }

  String? _accountError(String? value) =>
      _requiredText(value, 'requests.broadband_account') ??
      apiFieldError('broadband_account_number');

  String? _phoneError(String? value) {
    if (value == null || value.trim().isEmpty) {
      return _requiredMessage('requests.phone');
    }
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) return 'login.phone_invalid'.tr();

    final normalized = PhoneNumber.normalize(value);
    if (normalized == null || !PhoneNumber.isSupported(normalized)) {
      return 'login.phone_invalid'.tr();
    }
    return apiFieldError('contact_phone');
  }

  String? _currentAddressError(String? value) =>
      _requiredMaxLengthField(value, 255, 'relocation.current_address') ??
      apiFieldError('current_address');

  String? _newAddressError(String? value) =>
      _requiredMaxLengthField(value, 255, 'relocation.new_address') ??
      apiFieldError('new_address');

  String? _detailsError(String? value) =>
      _maxLengthField(value, 255) ?? apiFieldError('details');

  String? _requiredText(String? value, String fieldKey) {
    if (value == null || value.trim().isEmpty) {
      return _requiredMessage(fieldKey);
    }
    return null;
  }

  String? _requiredMaxLengthField(
    String? value,
    int maxLength,
    String fieldKey,
  ) {
    final requiredError = _requiredText(value, fieldKey);
    if (requiredError != null) return requiredError;
    return _maxLengthField(value, maxLength);
  }

  String? _maxLengthField(String? value, int maxLength) {
    if (value != null && value.runes.length > maxLength) {
      return 'requests.max_length'.tr(
        namedArgs: {'max': maxLength.toString()},
      );
    }
    return null;
  }
}
