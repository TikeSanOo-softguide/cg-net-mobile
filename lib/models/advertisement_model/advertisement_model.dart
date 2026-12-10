/// Pop ups
class Advertisement {
  const Advertisement({
    required this.image,
    this.localPath,
  });

  final String image;
  final String? localPath;
}

/// Full-screen skip-timer promo shown before the advertisement step.
class SkipTimerPromo {
  const SkipTimerPromo({
    required this.image,
    this.durationSeconds = 5,
    this.localPath,
  });

  final String image;
  final int durationSeconds;
  final String? localPath;
}

class BannerModel {
  const BannerModel({
    required this.image,
    this.localPath,
  });

  final String image;

  /// Downloaded file on this phone. Empty until the image is saved.
  final String? localPath;
}
