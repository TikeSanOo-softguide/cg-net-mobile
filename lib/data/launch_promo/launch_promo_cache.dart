import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/storage/local_prefs/local_prefs.dart';
import '../../models/advertisement_model/advertisement_model.dart';

class CachedLaunchPromos {
  const CachedLaunchPromos({
    required this.skipTimerPromo,
    required this.activeAdvertisements,
  });

  final SkipTimerPromo? skipTimerPromo;
  final List<Advertisement> activeAdvertisements;
}

class _SavedPromoImage {
  const _SavedPromoImage({
    required this.url,
    required this.fileName,
    this.durationSeconds,
  });

  final String url;
  final String fileName;
  final int? durationSeconds;

  Map<String, Object?> toJson() => {
        'url': url,
        'file': fileName,
        if (durationSeconds != null) 'duration': durationSeconds,
      };
}

class _SavedLaunchPromos {
  const _SavedLaunchPromos({
    this.skipTimerPromo,
    this.activeAdvertisements = const [],
  });

  final _SavedPromoImage? skipTimerPromo;
  final List<_SavedPromoImage> activeAdvertisements;

  List<_SavedPromoImage> get images => [
        if (skipTimerPromo != null) skipTimerPromo!,
        ...activeAdvertisements,
      ];

  Map<String, Object?> toJson() => {
        'skip': skipTimerPromo?.toJson(),
        'ads': activeAdvertisements.map((image) => image.toJson()).toList(),
      };
}

/// Stores launch intro and advertisement images for offline startup.
class LaunchPromoCache {
  LaunchPromoCache({
    required SharedPreferences preferences,
    required Future<Directory> Function() cacheDirectory,
    Dio? imageClient,
  })  : _preferences = preferences,
        _cacheDirectory = cacheDirectory,
        _images = imageClient ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 20),
                responseType: ResponseType.bytes,
                headers: const {'Accept': 'image/*,*/*'},
              ),
            );

  static const folderName = 'launch_promos';

  final SharedPreferences _preferences;
  final Future<Directory> Function() _cacheDirectory;
  final Dio _images;

  String _keyFor(String language) =>
      '${LocalPrefs.launchPromoCacheKey}:$language';

  Future<CachedLaunchPromos?> read(String language) async {
    final saved = _decode(_preferences.getString(_keyFor(language)));
    if (saved == null) return null;

    final folder = await _folder();
    SkipTimerPromo? skip;
    final skipImage = saved.skipTimerPromo;
    if (skipImage != null) {
      final path = await _existingPath(folder, skipImage.fileName);
      if (path != null) {
        skip = SkipTimerPromo(
          image: skipImage.url,
          durationSeconds: skipImage.durationSeconds ?? 5,
          localPath: path,
        );
      }
    }

    final advertisements = <Advertisement>[];
    for (final image in saved.activeAdvertisements) {
      final path = await _existingPath(folder, image.fileName);
      if (path != null) {
        advertisements.add(Advertisement(image: image.url, localPath: path));
      }
    }

    if (skip == null && advertisements.isEmpty) return null;
    return CachedLaunchPromos(
      skipTimerPromo: skip,
      activeAdvertisements: advertisements,
    );
  }

  Future<CachedLaunchPromos> write(
    String language, {
    required SkipTimerPromo? skipTimerPromo,
    required List<Advertisement> activeAdvertisements,
  }) async {
    final folder = await _folder();
    final previous = _decode(_preferences.getString(_keyFor(language))) ??
        const _SavedLaunchPromos();
    final previousFiles =
        previous.images.map((image) => image.fileName).toSet();
    final downloadedFiles = <String>{};

    final skipImage = await _saveImage(
      folder,
      skipTimerPromo?.image,
      durationSeconds: skipTimerPromo?.durationSeconds,
      downloadedFiles: downloadedFiles,
    );
    final adImages = <_SavedPromoImage>[];
    var allImagesSaved = skipTimerPromo == null ||
        skipTimerPromo.image.trim().isEmpty ||
        skipImage != null;

    for (final advertisement in activeAdvertisements) {
      final url = advertisement.image.trim();
      if (url.isEmpty) continue;
      final image = await _saveImage(
        folder,
        url,
        downloadedFiles: downloadedFiles,
      );
      if (image == null) {
        allImagesSaved = false;
      } else {
        adImages.add(image);
      }
    }

    if (!allImagesSaved) {
      for (final fileName in downloadedFiles.difference(previousFiles)) {
        final file = File('${folder.path}/$fileName');
        if (await file.exists()) await file.delete();
      }
      return _withAvailablePaths(
        folder,
        skipTimerPromo,
        activeAdvertisements,
      );
    }

    final next = _SavedLaunchPromos(
      skipTimerPromo: skipImage,
      activeAdvertisements: adImages,
    );
    await _preferences.setString(
      _keyFor(language),
      jsonEncode(next.toJson()),
    );
    await _deleteDropped(language, previous, next, folder);
    return _withSavedPaths(folder, next);
  }

  Future<CachedLaunchPromos> _withAvailablePaths(
    Directory folder,
    SkipTimerPromo? skipTimerPromo,
    List<Advertisement> advertisements,
  ) async {
    Future<String?> availablePath(String? url) async {
      if (url == null || url.trim().isEmpty) return null;
      return _existingPath(folder, _fileName(url.trim()));
    }

    final skipPath = await availablePath(skipTimerPromo?.image);
    final savedSkip = skipTimerPromo == null
        ? null
        : SkipTimerPromo(
            image: skipTimerPromo.image,
            durationSeconds: skipTimerPromo.durationSeconds,
            localPath: skipPath,
          );
    final savedAds = <Advertisement>[];
    for (final advertisement in advertisements) {
      savedAds.add(
        Advertisement(
          image: advertisement.image,
          localPath: await availablePath(advertisement.image),
        ),
      );
    }
    return CachedLaunchPromos(
      skipTimerPromo: savedSkip,
      activeAdvertisements: savedAds,
    );
  }

  Future<CachedLaunchPromos> _withSavedPaths(
    Directory folder,
    _SavedLaunchPromos saved,
  ) async {
    final skipImage = saved.skipTimerPromo;
    final skipPath = skipImage == null
        ? null
        : await _existingPath(folder, skipImage.fileName);
    final skip = skipImage == null || skipPath == null
        ? null
        : SkipTimerPromo(
            image: skipImage.url,
            durationSeconds: skipImage.durationSeconds ?? 5,
            localPath: skipPath,
          );
    final advertisements = <Advertisement>[];
    for (final image in saved.activeAdvertisements) {
      final path = await _existingPath(folder, image.fileName);
      if (path != null) {
        advertisements.add(Advertisement(image: image.url, localPath: path));
      }
    }
    return CachedLaunchPromos(
      skipTimerPromo: skip,
      activeAdvertisements: advertisements,
    );
  }

  Future<_SavedPromoImage?> _saveImage(
    Directory folder,
    String? value, {
    int? durationSeconds,
    required Set<String> downloadedFiles,
  }) async {
    final url = value?.trim() ?? '';
    if (url.isEmpty) return null;
    final fileName = _fileName(url);
    final file = File('${folder.path}/$fileName');
    final alreadySaved = await file.exists() && await file.length() > 0;
    if (!alreadySaved) {
      if (!await _download(url, file)) return null;
      downloadedFiles.add(fileName);
    }
    return _SavedPromoImage(
      url: url,
      fileName: fileName,
      durationSeconds: durationSeconds,
    );
  }

  Future<Directory> _folder() async {
    final root = await _cacheDirectory();
    final folder = Directory('${root.path}/$folderName');
    if (!await folder.exists()) await folder.create(recursive: true);
    return folder;
  }

  Future<String?> _existingPath(Directory folder, String fileName) async {
    final file = File('${folder.path}/$fileName');
    if (!await file.exists() || await file.length() <= 0) return null;
    return file.path;
  }

  Future<bool> _download(String url, File file) async {
    final part = File('${file.path}.part');
    try {
      final response = await _images.get<List<int>>(url);
      final bytes = response.data;
      final type = response.headers.value(Headers.contentTypeHeader) ?? '';
      if (bytes == null || bytes.isEmpty || !_canStore(bytes, type)) {
        return false;
      }
      await part.writeAsBytes(bytes, flush: true);
      if (await file.exists()) await file.delete();
      await part.rename(file.path);
      return await file.exists() && await file.length() > 0;
    } catch (_) {
      if (await part.exists()) await part.delete();
      return false;
    }
  }

  Future<void> _deleteDropped(
    String language,
    _SavedLaunchPromos previous,
    _SavedLaunchPromos next,
    Directory folder,
  ) async {
    final usedElsewhere = <String>{};
    final ownKey = _keyFor(language);
    final prefix = '${LocalPrefs.launchPromoCacheKey}:';
    for (final key in _preferences.getKeys()) {
      if (!key.startsWith(prefix) || key == ownKey) continue;
      for (final image in (_decode(_preferences.getString(key))?.images ??
          const <_SavedPromoImage>[])) {
        usedElsewhere.add(image.fileName);
      }
    }

    final kept = next.images.map((image) => image.fileName).toSet();
    for (final image in previous.images) {
      if (kept.contains(image.fileName) ||
          usedElsewhere.contains(image.fileName)) {
        continue;
      }
      final file = File('${folder.path}/${image.fileName}');
      if (await file.exists()) await file.delete();
    }
  }

  _SavedLaunchPromos? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final skip = _decodeImage(decoded['skip']);
      final adsRaw = decoded['ads'];
      final ads = <_SavedPromoImage>[];
      if (adsRaw is List) {
        for (final item in adsRaw) {
          final image = _decodeImage(item);
          if (image != null) ads.add(image);
        }
      }
      return _SavedLaunchPromos(
        skipTimerPromo: skip,
        activeAdvertisements: ads,
      );
    } catch (_) {
      return null;
    }
  }

  _SavedPromoImage? _decodeImage(Object? value) {
    if (value is! Map) return null;
    final url = value['url']?.toString().trim() ?? '';
    final fileName = value['file']?.toString().trim() ?? '';
    final duration = value['duration'];
    if (url.isEmpty ||
        fileName.isEmpty ||
        fileName.contains('..') ||
        fileName.contains('/') ||
        fileName.contains('\\')) {
      return null;
    }
    return _SavedPromoImage(
      url: url,
      fileName: fileName,
      durationSeconds: duration is num ? duration.toInt() : null,
    );
  }

  bool _canStore(List<int> bytes, String type) {
    final value = type.toLowerCase().split(';').first.trim();
    if (value.startsWith('text/') ||
        value.contains('json') ||
        value.contains('html') ||
        value.contains('xml')) {
      return false;
    }
    if (value.startsWith('image/')) return true;
    return _looksLikeImage(bytes);
  }

  bool _looksLikeImage(List<int> bytes) {
    if (bytes.length < 12) return false;
    final jpeg = bytes[0] == 0xFF && bytes[1] == 0xD8;
    final png = bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E;
    final gif = bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46;
    final webp = bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50;
    return jpeg || png || gif || webp;
  }

  String _fileName(String url) {
    var hash = 0xcbf29ce484222325;
    for (final unit in url.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }
}
