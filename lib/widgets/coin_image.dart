import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

import '../models/app_constants.dart';
import '../services/app_cache_manager.dart';

enum CoinImageType { coin, flag, value, yearIcon }

class CoinImage extends StatefulWidget {
  final String? filename;
  final CoinImageType type;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const CoinImage({
    super.key,
    required this.filename,
    this.type = CoinImageType.coin,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.borderRadius,
  });

  String? get _url {
    if (filename == null || filename!.isEmpty) return null;
    switch (type) {
      case CoinImageType.coin:
        return AppConstants.coinImageUrl(filename!);
      case CoinImageType.flag:
        return AppConstants.flagImageUrl(filename!);
      case CoinImageType.value:
        return AppConstants.valueImageUrl(filename!);
      case CoinImageType.yearIcon:
        return AppConstants.iconImageUrl(filename!);
    }
  }

  @override
  State<CoinImage> createState() => _CoinImageState();
}

class _CoinImageState extends State<CoinImage> {
  Future<FileInfo?>? _cachedFile;

  @override
  void initState() {
    super.initState();
    _checkCache(widget._url);
  }

  @override
  void didUpdateWidget(CoinImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget._url != oldWidget._url) {
      _checkCache(widget._url);
    }
  }

  void _checkCache(String? url) {
    _cachedFile = url == null
        ? null
        : AppCacheManager.instance.getFileFromCache(url);
  }

  @override
  Widget build(BuildContext context) {
    final url = widget._url;
    final colorScheme = Theme.of(context).colorScheme;
    final width = widget.width;
    final height = widget.height;
    final isFlag = widget.type == CoinImageType.flag;
    final flagRadius = math.min(width ?? 40, height ?? 40) * 0.08;
    final borderRadius =
        widget.borderRadius ??
        (isFlag ? BorderRadius.circular(flagRadius) : null);

    final shimmer = Shimmer.fromColors(
      baseColor: colorScheme.surfaceContainerHighest,
      highlightColor: colorScheme.surfaceContainerLow,
      child: Container(width: width, height: height, color: Colors.white),
    );
    final shimmerPlaceholder = isFlag
        ? ClipRRect(
            borderRadius: BorderRadius.circular(flagRadius),
            child: shimmer,
          )
        : shimmer;

    final staticPlaceholderContent = Container(
      width: width,
      height: height,
      color: colorScheme.surfaceContainerHighest,
    );
    final staticPlaceholder = isFlag
        ? ClipRRect(
            borderRadius: BorderRadius.circular(flagRadius),
            child: staticPlaceholderContent,
          )
        : staticPlaceholderContent;

    final errorWidget = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: borderRadius,
      ),
      child: Icon(
        widget.type == CoinImageType.flag ? Icons.flag : Icons.euro,
        color: colorScheme.onSurfaceVariant,
        size: (width ?? 40) * 0.5,
      ),
    );

    if (url == null) return errorWidget;

    Widget image = FutureBuilder<FileInfo?>(
      future: _cachedFile,
      builder: (context, snapshot) {
        final cachedFile = snapshot.data;
        if (snapshot.connectionState == ConnectionState.waiting) {
          return staticPlaceholder;
        }

        if (cachedFile != null &&
            cachedFile.validTill.isAfter(DateTime.now())) {
          if (isFlag) {
            return _buildRoundedFlag(FileImage(cachedFile.file));
          }
          return Image.file(
            cachedFile.file,
            width: width,
            height: height,
            fit: widget.fit,
            errorBuilder: (_, _, _) => errorWidget,
          );
        }

        final hasConfirmedMiss =
            snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError &&
            cachedFile == null;

        return CachedNetworkImage(
          imageUrl: url,
          cacheManager: AppCacheManager.instance,
          width: width,
          height: height,
          fit: widget.fit,
          imageBuilder: isFlag
              ? (_, imageProvider) => _buildRoundedFlag(imageProvider)
              : null,
          placeholder: (_, _) =>
              hasConfirmedMiss ? shimmerPlaceholder : staticPlaceholder,
          errorWidget: (_, _, _) => errorWidget,
        );
      },
    );

    if (borderRadius != null && !isFlag) {
      image = ClipRRect(borderRadius: borderRadius, child: image);
    }

    return image;
  }

  Widget _buildRoundedFlag(ImageProvider<Object> imageProvider) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: FittedBox(
        fit: widget.fit,
        child: ClipPath(
          clipper: const _ProportionalFlagClipper(),
          child: Image(image: imageProvider),
        ),
      ),
    );
  }
}

class _ProportionalFlagClipper extends CustomClipper<Path> {
  const _ProportionalFlagClipper();

  @override
  Path getClip(Size size) {
    final radius = math.min(size.width, size.height) * 0.08;
    return Path()..addRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
    );
  }

  @override
  bool shouldReclip(_ProportionalFlagClipper oldClipper) => false;
}
