import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../core/theme/app_colors/app_colors.dart';
import '../../core/theme/app_style/app_style.dart';
import '../../core/theme/app_theme/app_theme.dart';
import '../app_card/app_card.dart';

/// Shared request list card: status, ticket, description, and date.
class RequestTicketCard extends StatefulWidget {
  const RequestTicketCard({
    super.key,
    required this.statusLabel,
    required this.statusColor,
    required this.ticketNumber,
    required this.subject,
    this.createdAt,
    this.onEdit,
    this.onCancel,
    this.cancelTooltip,
    this.onOpen,
    this.details = const [],
  });

  final String statusLabel;
  final Color statusColor;
  final String? ticketNumber;

  /// Request type inserted as `{name}`.
  ///
  /// Format: `{name} အသေးစိတ်ကို ကြည့်ရှုနိုင်ပါသည်။`
  /// Example: `Relocation အသေးစိတ်ကို ကြည့်ရှုနိုင်ပါသည်။`
  final String subject;

  final String? createdAt;
  final VoidCallback? onEdit;
  final VoidCallback? onCancel;
  final String? cancelTooltip;
  final VoidCallback? onOpen;
  final List<Widget> details;

  @override
  State<RequestTicketCard> createState() => _RequestTicketCardState();
}

class _RequestTicketCardState extends State<RequestTicketCard> {
  bool _expanded = false;

  /// `{name} အသေးစိတ်ကို ကြည့်ရှုနိုင်ပါသည်။`
  String? get _description {
    final name = widget.subject.trim();
    if (name.isEmpty) return null;
    return 'requests.card_description'.tr(namedArgs: {'name': name});
  }

  Widget _cancelButton() {
    final button = Material(
      color: const Color(0xFFF8E8E6),
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: widget.onCancel,
        borderRadius: BorderRadius.circular(6),
        child: const SizedBox(
          width: 26,
          height: 24,
          child: Icon(
            LucideIcons.trash,
            size: 14,
            color: AppColors.error,
          ),
        ),
      ),
    );
    final tip = widget.cancelTooltip;
    if (tip == null || tip.isEmpty) return button;
    return Tooltip(message: tip, child: button);
  }

  @override
  Widget build(BuildContext context) {
    final ticket = widget.ticketNumber?.trim() ?? '';
    final canEdit = widget.onEdit != null;
    final canCancel = widget.onCancel != null;
    final opensPage = widget.onOpen != null;
    final description = _description;

    return AppCard(
      elevated: false,
      bordered: false,
      padding: EdgeInsets.zero,
      borderRadius: AppStyle.borderRadiusListCard,
      onTap: widget.onOpen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'requests.ticket_number'.tr(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.caption().copyWith(fontSize: 11),
                  ),
                ),
                const SizedBox(width: 8),
                _StatusChip(
                  label: widget.statusLabel,
                  color: widget.statusColor,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              ticket.isEmpty ? '—' : ticket,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.english(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
                height: 1.2,
                letterSpacing: 0.4,
              ),
            ),
            if (description != null) ...[
              const SizedBox(height: 8),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.english(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textSecondary,
                  height: AppTheme.lineHeightMyanmarSafe,
                  letterSpacing: 0,
                ),
              ),
            ],
            if (!opensPage && widget.createdAt != null) ...[
              const SizedBox(height: 4),
              Text(
                widget.createdAt!,
                style: AppTheme.caption().copyWith(fontSize: 12),
              ),
            ],
            if (!opensPage) ...[
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: _expanded
                    ? Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Column(children: widget.details),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () => setState(() => _expanded = !_expanded),
                borderRadius: BorderRadius.circular(8),
                splashColor: Colors.transparent,
                highlightColor: Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _expanded
                            ? 'common.see_less'.tr()
                            : 'common.see_more'.tr(),
                        style: AppTheme.caption(
                          color: AppColors.primary,
                          weight: FontWeight.w600,
                        ).copyWith(fontSize: 10),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        _expanded
                            ? LucideIcons.chevron_up
                            : LucideIcons.chevron_down,
                        size: 12,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (opensPage) ...[
              const SizedBox(height: 12),
              const Divider(height: 1, thickness: 1, color: AppColors.borderLight),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (canEdit || canCancel) ...[
                    if (canEdit)
                      Material(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          onTap: widget.onEdit,
                          borderRadius: BorderRadius.circular(6),
                          splashColor:
                              AppColors.primary.withValues(alpha: 0.08),
                          highlightColor:
                              AppColors.primary.withValues(alpha: 0.04),
                          child: const SizedBox(
                            width: 26,
                            height: 24,
                            child: Center(
                              child: Image(
                                image: AssetImage(
                                  'assets/images/profile/edit.png',
                                ),
                                width: 14,
                                height: 14,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (canEdit && canCancel) const SizedBox(width: 8),
                    if (canCancel) _cancelButton(),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: widget.createdAt == null
                        ? const SizedBox.shrink()
                        : Text(
                            widget.createdAt!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: (canEdit || canCancel)
                                ? TextAlign.end
                                : TextAlign.start,
                            style: AppTheme.caption().copyWith(fontSize: 12),
                          ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    LucideIcons.chevron_right,
                    size: 16,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _statusFill(color),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTheme.english(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
          height: AppTheme.lineHeightMyanmarSafe,
          letterSpacing: 0,
        ),
      ),
    );
  }
}

Color _statusFill(Color statusColor) {
  if (statusColor == AppColors.success) return const Color(0xFFE5F4EC);
  if (statusColor == AppColors.warning) return const Color(0xFFFFF1E0);
  if (statusColor == AppColors.error) return const Color(0xFFFDECEA);
  return const Color(0xFFEEF1F5);
}
