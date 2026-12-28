import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

/// Resolves and renders an order image in any of the 3 supported formats:
/// 1. Base64 data URI: `data:image/...;base64,...` -> Image.memory
/// 2. Full URL: `http://...` or `https://...` -> Image.network
/// 3. Relative path: `/uploads/...` -> joined with activeBaseUrl -> Image.network
class OrderImageRenderer extends StatelessWidget {
  final String rawSource;
  final String activeBaseUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final bool darkBackground;

  const OrderImageRenderer({
    super.key,
    required this.rawSource,
    required this.activeBaseUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.darkBackground = false,
  });

  static final Map<int, Uint8List> _decodedCache = <int, Uint8List>{};

  static Uint8List? decodeDataUri(String source) {
    final trimmed = source.trim();
    if (!trimmed.startsWith('data:image')) return null;
    final commaIdx = trimmed.indexOf(',');
    if (commaIdx < 0 || commaIdx >= trimmed.length - 1) return null;

    final key = trimmed.hashCode ^ trimmed.length;
    final cached = _decodedCache[key];
    if (cached != null) return cached;

    try {
      final b64 = trimmed.substring(commaIdx + 1).replaceAll(RegExp(r'\s+'), '');
      final bytes = base64Decode(b64);
      if (_decodedCache.length > 60) {
        _decodedCache.remove(_decodedCache.keys.first);
      }
      _decodedCache[key] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  static String resolveNetworkUrl(String source, String activeBaseUrl) {
    final trimmed = source.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final cleanBase = activeBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$cleanBase$cleanPath';
  }

  Widget _errorWidget(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: width,
      height: height,
      color: darkBackground
          ? Colors.grey.shade900
          : theme.colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.broken_image_outlined,
            size: (width != null && width! <= 72) ? 22 : 40,
            color: darkBackground
                ? Colors.white70
                : theme.colorScheme.onSurfaceVariant,
          ),
          if (width == null || width! > 120) ...[
            const SizedBox(height: 8),
            Text(
              'تعذر تحميل الصورة',
              style: TextStyle(
                color: darkBackground
                    ? Colors.white70
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = rawSource.trim();
    if (trimmed.isEmpty) return _errorWidget(context);

    // 1. Base64 data:image URI
    if (trimmed.startsWith('data:image')) {
      final bytes = decodeDataUri(trimmed);
      if (bytes == null || bytes.isEmpty) return _errorWidget(context);
      return Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _errorWidget(context),
      );
    }

    // 2. Full URL (http/https) or 3. Relative path (/...) joined with activeBaseUrl
    final url = resolveNetworkUrl(trimmed, activeBaseUrl);
    if (url.isEmpty) return _errorWidget(context);

    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      loadingBuilder: (ctx, child, progress) {
        if (progress == null) return child;
        return Container(
          width: width,
          height: height,
          color: darkBackground
              ? Colors.black
              : Theme.of(ctx).colorScheme.surfaceContainerHighest.withAlpha(120),
          alignment: Alignment.center,
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: darkBackground ? Colors.white : null,
            ),
          ),
        );
      },
      errorBuilder: (_, __, ___) => _errorWidget(context),
    );
  }
}

/// Full-screen pinch-to-zoom Lightbox supporting swipe between multiple order images.
class OrderImageLightbox extends StatefulWidget {
  final List<String> images;
  final int initialIndex;
  final String activeBaseUrl;

  const OrderImageLightbox({
    super.key,
    required this.images,
    required this.initialIndex,
    required this.activeBaseUrl,
  });

  static Future<void> show(
    BuildContext context, {
    required List<String> images,
    required int initialIndex,
    required String activeBaseUrl,
  }) {
    if (images.isEmpty) return Future<void>.value();
    final safeIndex = initialIndex.clamp(0, images.length - 1);
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => OrderImageLightbox(
        images: images,
        initialIndex: safeIndex,
        activeBaseUrl: activeBaseUrl,
      ),
    );
  }

  @override
  State<OrderImageLightbox> createState() => _OrderImageLightboxState();
}

class _OrderImageLightboxState extends State<OrderImageLightbox> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.all(10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.images.length,
              onPageChanged: (i) => setState(() => _currentIndex = i),
              itemBuilder: (_, i) {
                return InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 5.0,
                  child: Center(
                    child: OrderImageRenderer(
                      rawSource: widget.images[i],
                      activeBaseUrl: widget.activeBaseUrl,
                      fit: BoxFit.contain,
                      darkBackground: true,
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: Colors.black54),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    tooltip: 'إغلاق',
                  ),
                  if (widget.images.length > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${_currentIndex + 1} / ${widget.images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable horizontal thumbnails strip for order_images (64x64 rounded).
class OrderImagesStrip extends StatelessWidget {
  final List<String> images;
  final String activeBaseUrl;
  final bool showHeader;
  final double thumbSize;

  const OrderImagesStrip({
    super.key,
    required this.images,
    required this.activeBaseUrl,
    this.showHeader = true,
    this.thumbSize = 64,
  });

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.photo_library_outlined,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'صور الألوان والموديلات المطلوبة (${images.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'انقر للتكبير',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        SizedBox(
          height: thumbSize,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: images.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (ctx, i) {
              return GestureDetector(
                onTap: () => OrderImageLightbox.show(
                  ctx,
                  images: images,
                  initialIndex: i,
                  activeBaseUrl: activeBaseUrl,
                ),
                child: Container(
                  width: thumbSize,
                  height: thumbSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant,
                      width: 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: OrderImageRenderer(
                      rawSource: images[i],
                      activeBaseUrl: activeBaseUrl,
                      width: thumbSize,
                      height: thumbSize,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
