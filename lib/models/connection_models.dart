enum ConnectionMode {
  auto,
  lan,
  tunnel,
}

enum ActiveRoute {
  lan,
  tunnel,
  offline,
}

extension ConnectionModeX on ConnectionMode {
  String get code {
    switch (this) {
      case ConnectionMode.auto:
        return 'auto';
      case ConnectionMode.lan:
        return 'lan';
      case ConnectionMode.tunnel:
        return 'tunnel';
    }
  }

  String get arabicLabel {
    switch (this) {
      case ConnectionMode.auto:
        return 'تلقائي (ذكي)';
      case ConnectionMode.lan:
        return 'محلي (LAN)';
      case ConnectionMode.tunnel:
        return 'سحابي (Cloudflare)';
    }
  }

  static ConnectionMode fromCode(String? raw) {
    switch (raw) {
      case 'lan':
        return ConnectionMode.lan;
      case 'tunnel':
        return ConnectionMode.tunnel;
      case 'auto':
      default:
        return ConnectionMode.auto;
    }
  }
}

extension ActiveRouteX on ActiveRoute {
  String get arabicLabel {
    switch (this) {
      case ActiveRoute.lan:
        return 'محلي';
      case ActiveRoute.tunnel:
        return 'سحابي';
      case ActiveRoute.offline:
        return 'غير متصل';
    }
  }
}

class ConnectionStatusSnapshot {
  final ConnectionMode mode;
  final ActiveRoute activeRoute;
  final String lanUrl;
  final String tunnelUrl;
  final String activeBaseUrl;
  final String? currentSubnet;
  final String? phoneLocalIp;
  final bool isAutoScanningLan;
  final DateTime? lastCheckedAt;
  final int? lastLatencyMs;

  const ConnectionStatusSnapshot({
    required this.mode,
    required this.activeRoute,
    required this.lanUrl,
    required this.tunnelUrl,
    required this.activeBaseUrl,
    this.currentSubnet,
    this.phoneLocalIp,
    this.isAutoScanningLan = false,
    this.lastCheckedAt,
    this.lastLatencyMs,
  });

  bool get isOnline => activeRoute != ActiveRoute.offline;
}
