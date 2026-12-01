import 'package:flutter/material.dart';

import '../../core/constants/app_info.dart';

/// The NUSFIN app logo (rounded square with wordmark).
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      AppInfo.logoAsset,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      semanticLabel: '${AppInfo.name} ${AppInfo.byline}',
    );
  }
}
