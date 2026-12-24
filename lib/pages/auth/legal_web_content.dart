import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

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

class _LegalWebContentState extends State<LegalWebContent> {
  late final WebViewController _controller;
  Uri? _initialUri;
  int _progress = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final uri = Uri.tryParse(widget.url);
    if (uri != null && isAllowedLegalWebUrl(uri)) {
      _initialUri = uri;
    } else {
      _failed = true;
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
              setState(() => _failed = true);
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
                ColoredBox(
                  color: AppColors.surface,
                  child: Center(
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
                            onPressed: () {
                              final uri = Uri.tryParse(widget.url);
                              if (uri == null || !isAllowedLegalWebUrl(uri)) {
                                setState(() {
                                  _failed = true;
                                  _progress = 0;
                                });
                                return;
                              }
                              setState(() {
                                _failed = false;
                                _progress = 0;
                              });
                              _controller.loadRequest(uri);
                            },
                            child: Text('common.retry'.tr()),
                          ),
                        ],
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
