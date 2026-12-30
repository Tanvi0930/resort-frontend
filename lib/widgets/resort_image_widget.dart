import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../file_server_config.dart';

class _CachedFolderResult {
  final List<String> urls;
  final DateTime fetchedAt;

  _CachedFolderResult(this.urls, this.fetchedAt);
}

class ResortImageHelper {
  static const Duration _cacheTtl = Duration(seconds: 60);
  static final Map<String, _CachedFolderResult> _folderCache = {};
  static final Map<String, Future<List<String>>> _inFlight = {};

  static String get _baseUrl {
    return FileServerConfig.fileServerUrl.trim().replaceAll(RegExp(r'/+$'), '');
  }

  /// Clears cached folder lookups so newly uploaded/deleted photos appear immediately.
  static void invalidateCache([String? identifier]) {
    if (identifier == null || identifier.trim().isEmpty) {
      _folderCache.clear();
      return;
    }
    final key = identifier.trim().toLowerCase();
    _folderCache.remove(key);
  }

  /// Safely encodes each path segment without double-encoding already encoded values.
  static String _encodePathSegments(String path) {
    final normalized = path.replaceAll('\\', '/');
    return normalized
        .split('/')
        .map((segment) {
          if (segment.isEmpty) return segment;
          try {
            return Uri.encodeComponent(Uri.decodeComponent(segment));
          } catch (_) {
            return Uri.encodeComponent(segment);
          }
        })
        .join('/');
  }

  /// Resolves relative or full network image URL to a valid, properly encoded file server URL.
  static String resolveUrl(String? url) {
    if (url == null || url.trim().isEmpty) return '';
    final trimmed = url.trim().replaceAll('\\', '/');

    if (trimmed.startsWith('blob:') ||
        trimmed.startsWith('file://') ||
        trimmed.startsWith('data:')) {
      return trimmed;
    }

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final parsed = Uri.tryParse(trimmed);
      if (parsed == null) return trimmed;
      final encodedPath = _encodePathSegments(parsed.path);
      return parsed.replace(path: encodedPath).toString();
    }

    final pathWithSlash = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$_baseUrl${_encodePathSegments(pathWithSlash)}';
  }

  /// Synchronously returns resolved image URLs from a resort's DB imageUrl property.
  static List<String> getResortImageUrls(Map<String, dynamic> resort) {
    final dbUrl = (resort['imageUrl'] ?? '').toString().trim();
    if (dbUrl.isEmpty) return [];

    final List<String> urls = [];
    final Set<String> seen = {};

    for (final raw in dbUrl.split(',')) {
      final trimmed = raw.trim();
      // Ignore stale blob: URLs from previous browser sessions
      if (trimmed.startsWith('blob:')) continue;
      final full = resolveUrl(trimmed);
      if (full.isNotEmpty && !seen.contains(full)) {
        seen.add(full);
        urls.add(full);
      }
    }

    return urls;
  }

  /// Fetches all image URLs stored in the File Server for a resort folder identifier.
  /// Uses a short in-memory cache and request deduplication to stay fast.
  static Future<List<String>> _fetchFolderUrls(String identifier) async {
    final clean = identifier.trim();
    if (clean.isEmpty) return [];
    final cacheKey = clean.toLowerCase();

    final cached = _folderCache[cacheKey];
    if (cached != null && DateTime.now().difference(cached.fetchedAt) < _cacheTtl) {
      return cached.urls;
    }

    final existingRequest = _inFlight[cacheKey];
    if (existingRequest != null) {
      return existingRequest;
    }

    final future = () async {
      try {
        final uri = Uri.parse(
          '$_baseUrl/api/files/resortimage/${Uri.encodeComponent(clean)}',
        );
        final response = await http.get(uri).timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          final body = jsonDecode(response.body);
          if (body is Map && body['success'] == true && body['data'] is List) {
            final List<String> urls = [];
            for (final item in body['data'] as List) {
              if (item is Map && item['url'] != null) {
                final resolved = resolveUrl(item['url'].toString());
                if (resolved.isNotEmpty) urls.add(resolved);
              }
            }
            _folderCache[cacheKey] = _CachedFolderResult(urls, DateTime.now());
            return urls;
          }
        } else {
          debugPrint('File server list returned ${response.statusCode} for "$clean"');
        }
      } catch (e) {
        debugPrint('File server fetch error for "$clean": $e');
      } finally {
        _inFlight.remove(cacheKey);
      }
      return <String>[];
    }();

    _inFlight[cacheKey] = future;
    return future;
  }

  /// Returns DB cover image URLs merged with all photos found in the resort's file-server folder.
  static Future<List<String>> fetchResortImageUrls(Map<String, dynamic> resort) async {
    final List<String> combined = [];
    final Set<String> seen = {};

    void addAllUnique(Iterable<String> items) {
      for (final u in items) {
        if (u.isNotEmpty && !seen.contains(u)) {
          seen.add(u);
          combined.add(u);
        }
      }
    }

    // Keep explicit DB imageUrl(s) first as cover photo
    addAllUnique(getResortImageUrls(resort));

    // Look up folder by name (supports both Resort and Booking maps) then fallback to id
    final resortName = (resort['name'] ?? resort['resortName'] ?? '').toString().trim();
    final resortId = (resort['id'] ?? resort['resortId'] ?? '').toString().trim();

    if (resortName.isNotEmpty) {
      final byName = await _fetchFolderUrls(resortName);
      addAllUnique(byName);
    }

    if (combined.isEmpty && resortId.isNotEmpty && resortId != 'null') {
      final byId = await _fetchFolderUrls(resortId);
      addAllUnique(byId);
    }

    return combined;
  }
}

/// Reusable Widget that displays an Auto-Scrolling Image Carousel for resort photos.
/// Shows DB cover image immediately and loads remaining folder images from File Server.
class ResortImageWidget extends StatefulWidget {
  final Map<String, dynamic> resort;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Duration autoScrollDuration;

  const ResortImageWidget({
    super.key,
    required this.resort,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholder,
    this.autoScrollDuration = const Duration(seconds: 3),
  });

  @override
  State<ResortImageWidget> createState() => _ResortImageWidgetState();
}

class _ResortImageWidgetState extends State<ResortImageWidget> {
  List<String> _resolvedUrls = [];
  bool _isLoading = true;
  int _loadToken = 0;

  PageController? _pageController;
  Timer? _autoScrollTimer;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _pageController?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ResortImageWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldUrl = oldWidget.resort['imageUrl']?.toString();
    final newUrl = widget.resort['imageUrl']?.toString();
    final oldName = (oldWidget.resort['name'] ?? oldWidget.resort['resortName'])?.toString();
    final newName = (widget.resort['name'] ?? widget.resort['resortName'])?.toString();
    final oldId = (oldWidget.resort['id'] ?? oldWidget.resort['resortId'])?.toString();
    final newId = (widget.resort['id'] ?? widget.resort['resortId'])?.toString();

    if (oldUrl != newUrl || oldName != newName || oldId != newId) {
      _loadImages();
    }
  }

  void _applyUrls(List<String> urls, {required bool loading}) {
    if (!mounted) return;

    final changed = urls.length != _resolvedUrls.length ||
        List.generate(urls.length, (i) => urls[i] != _resolvedUrls[i]).any((e) => e);

    setState(() {
      _resolvedUrls = urls;
      _isLoading = loading;
      if (changed) _currentPage = 0;
    });

    if (changed) {
      _autoScrollTimer?.cancel();
      if (urls.length > 1) {
        _pageController?.dispose();
        _pageController = PageController(initialPage: 0);
        _startAutoScroll();
      }
    }
  }

  Future<void> _loadImages() async {
    final token = ++_loadToken;
    _autoScrollTimer?.cancel();

    // Step 1: Show DB imageUrl immediately (zero wait)
    final immediateUrls = ResortImageHelper.getResortImageUrls(widget.resort);
    _applyUrls(immediateUrls, loading: immediateUrls.isEmpty);

    // Step 2: Fetch folder photos from File Server (cached) to fill empty covers & carousels
    final mergedUrls = await ResortImageHelper.fetchResortImageUrls(widget.resort);
    if (!mounted || token != _loadToken) return;

    _applyUrls(mergedUrls, loading: false);
  }

  void _startAutoScroll() {
    _autoScrollTimer?.cancel();
    if (_resolvedUrls.length <= 1) return;

    _autoScrollTimer = Timer.periodic(widget.autoScrollDuration, (timer) {
      if (!mounted || _pageController == null || !_pageController!.hasClients) return;
      final nextPage = (_currentPage + 1) % _resolvedUrls.length;
      _pageController!.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    });
  }

  Widget _defaultPlaceholder({bool showSpinner = false}) {
    return Container(
      width: widget.width ?? double.infinity,
      height: widget.height ?? 160,
      color: const Color(0xFFF0F4F2),
      child: Center(
        child: showSpinner
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF006E65),
                ),
              )
            : const Icon(Icons.villa_outlined, size: 40, color: Color(0xFF3E7C59)),
      ),
    );
  }

  Widget _buildNetworkImage(String url) {
    return Image.network(
      url,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return widget.placeholder ?? _defaultPlaceholder(showSpinner: true);
      },
      errorBuilder: (ctx, err, stack) {
        debugPrint('Image load failed: $url -> $err');
        return widget.placeholder ?? _defaultPlaceholder();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (_resolvedUrls.isEmpty) {
      content = widget.placeholder ?? _defaultPlaceholder(showSpinner: _isLoading);
    } else if (_resolvedUrls.length == 1) {
      content = _buildNetworkImage(_resolvedUrls.first);
    } else {
      // Multiple images available -> Auto-scrolling Carousel!
      content = Stack(
        alignment: Alignment.bottomCenter,
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: _resolvedUrls.length,
            onPageChanged: (idx) {
              setState(() {
                _currentPage = idx;
              });
            },
            itemBuilder: (context, index) => _buildNetworkImage(_resolvedUrls[index]),
          ),

          // Animated Dot Indicator Pills
          Positioned(
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(_resolvedUrls.length, (idx) {
                  final isActive = idx == _currentPage;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    width: isActive ? 14 : 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      );
    }

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: content,
        ),
      );
    }

    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: content,
    );
  }
}
