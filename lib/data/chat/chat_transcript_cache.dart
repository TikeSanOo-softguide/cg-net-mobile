import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/storage/local_prefs/local_prefs.dart';
import 'chat_repository.dart';

/// Last support-chat transcript. Already-received messages stay available offline.
class ChatTranscriptCache {
  ChatTranscriptCache(
    this._preferences, {
    required String? ownerId,
    ChatChannel channel = ChatChannel.bot,
  })  : _ownerId = ownerId?.trim(),
        _cacheKey = channel == ChatChannel.staff
            ? LocalPrefs.staffChatCacheKey
            : LocalPrefs.botChatCacheKey;

  final SharedPreferences? _preferences;
  final String? _ownerId;
  final String _cacheKey;

  String? get _ownerCacheKey =>
      _ownerId == null || _ownerId.isEmpty ? null : '$_cacheKey:$_ownerId';

  Map<String, dynamic>? read() {
    final key = _ownerCacheKey;
    if (key == null) return null;
    final raw = _preferences?.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return Map<String, dynamic>.from(decoded);
    } catch (error, stackTrace) {
      debugPrint('[Chat cache] Could not read $key: $error');
      debugPrintStack(stackTrace: stackTrace);
      return null;
    }
  }

  Future<void> save(Map<String, dynamic> json) async {
    final key = _ownerCacheKey;
    if (key == null) return;
    await _preferences?.setString(key, jsonEncode(json));
  }

  Future<void> clear() async {
    final key = _ownerCacheKey;
    if (key != null) {
      await _preferences?.remove(key);
    }
  }
}
