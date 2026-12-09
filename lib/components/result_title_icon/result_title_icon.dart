import 'package:flutter/material.dart';

/// Success-page check icon. Pass [color] to tint it for other statuses.
class ResultTitleIcon extends StatelessWidget {
  const ResultTitleIcon({super.key, this.color});

  static const asset = 'assets/images/dialogs/check.png';

  final Color? color;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      asset,
      width: 43,
      height: 43,
      fit: BoxFit.contain,
    );
    final tint = color;
    if (tint == null) return image;
    return ColorFiltered(
      colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
      child: image,
    );
  }
}
