import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../core/network/network_status.dart';
import '../../core/theme/app_colors/app_colors.dart';
import '../../core/theme/app_theme/app_theme.dart';

const String legalWebHost = 'wallet.chenguangnetwork.com';

String legalUrlForLocale(String path, String languageCode) {
  return Uri.https(
    legalWebHost,
    path,
    {'lang': languageCode},
  ).toString();
}

bool isAllowedLegalWebUrl(Uri uri) {
  return uri.scheme == 'https' &&
      uri.host.toLowerCase() == legalWebHost &&
      uri.userInfo.isEmpty &&
      uri.port == 443;
}

bool isExternalLaunchUrl(Uri uri) {
  return uri.scheme == 'https' &&
      uri.host.isNotEmpty &&
      uri.host.toLowerCase() != legalWebHost &&
      uri.userInfo.isEmpty;
}

class LegalWebContent extends StatefulWidget {
  const LegalWebContent({super.key, required this.url});

  final String url;

  @override
  State<LegalWebContent> createState() => _LegalWebContentState();
}

enum _LegalLoadFailure { generic, offline, server }

class _LegalWebContentState extends State<LegalWebContent> {
  late final WebViewController _controller;
  Uri? _initialUri;
  int _progress = 0;
  bool _failed = false;
  _LegalLoadFailure _failure = _LegalLoadFailure.generic;

  static bool _isNetworkError(WebResourceErrorType? type) {
    return type == WebResourceErrorType.connect ||
        type == WebResourceErrorType.hostLookup ||
        type == WebResourceErrorType.timeout ||
        type == WebResourceErrorType.io;
  }

  void _retry() {
    final uri = Uri.tryParse(widget.url);
    if (uri == null || !isAllowedLegalWebUrl(uri)) {
      setState(() {
        _failed = true;
        _failure = _LegalLoadFailure.generic;
        _progress = 0;
      });
      return;
    }
    setState(() {
      _failed = false;
      _failure = _LegalLoadFailure.generic;
      _progress = 0;
    });
    _controller.loadRequest(uri);
  }

  @override
  void initState() {
    super.initState();
    final uri = Uri.tryParse(widget.url);
    if (uri != null && isAllowedLegalWebUrl(uri)) {
      _initialUri = uri;
    } else {
      _failed = true;
      _failure = _LegalLoadFailure.generic;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.surface)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri != null && isAllowedLegalWebUrl(uri)) {
              return NavigationDecision.navigate;
            }
            if (uri != null && isExternalLaunchUrl(uri)) {
              launchUrl(uri, mode: LaunchMode.externalApplication);
            }
            return NavigationDecision.prevent;
          },
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress);
          },
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _failed = false;
                _progress = 0;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _progress = 100);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame != false && mounted) {
              setState(() {
                _failed = true;
                if (!_isNetworkError(error.errorType)) {
                  _failure = _LegalLoadFailure.generic;
                } else if (NetworkStatusSnapshot.current ==
                    NetworkStatus.offline) {
                  _failure = _LegalLoadFailure.offline;
                } else {
                  _failure = _LegalLoadFailure.server;
                }
              });
            }
          },
        ),
      );
    final initialUri = _initialUri;
    if (initialUri != null) {
      _controller.loadRequest(initialUri);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_progress < 100 && !_failed)
          LinearProgressIndicator(
            value: _progress == 0 ? null : _progress / 100,
            minHeight: 2,
            backgroundColor: AppColors.primaryLight,
            color: AppColors.primary,
          ),
        Expanded(
          child: Stack(
            children: [
              WebViewWidget(controller: _controller),
              if (_failed)
                Positioned.fill(
                  child: ColoredBox(
                    color: AppColors.surface,
                    child: _failure == _LegalLoadFailure.offline
                        ? OfflineEmptyState(
                            scrollable: false,
                            onRetry: _retry,
                          )
                        : _failure == _LegalLoadFailure.server
                            ? ServerUnavailableEmptyState(
                                scrollable: false,
                                recoveryKey: 'legal-web',
                                onRetry: _retry,
                              )
                            : Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'common.error'.tr(),
                                        textAlign: TextAlign.center,
                                        style: AppTheme.english(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'common.retry'.tr(),
                                        textAlign: TextAlign.center,
                                        style: AppTheme.english(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w400,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      OutlinedButton(
                                        onPressed: _retry,
                                        child: Text('common.retry'.tr()),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
