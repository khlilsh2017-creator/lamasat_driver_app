import 'package:flutter/material.dart';

enum CardDensity {
  detailed, // مفصل (كالنسخة السحابية)
  balanced, // متوازن
  compact,  // مضغوط (سريع)
}

enum OrderSortMode {
  newest,      // الأحدث أولاً
  oldest,      // الأقدم أولاً
  highestDue,  // الأعلى مبلغاً
  activeFirst, // النشطة أولاً
}

enum ItemsViewMode {
  list,  // قائمة بطاقات
  table, // جدول (الصنف | العدد | الإجمالي | الملاحظة)
}

class AccentPreset {
  final String key;
  final String label;
  final Color color;

  const AccentPreset(this.key, this.label, this.color);

  static const List<AccentPreset> all = [
    AccentPreset('blue', 'أزرق كلاسيكي', Color(0xFF2563EB)),
    AccentPreset('indigo', 'نيلي عصري', Color(0xFF4F46E5)),
    AccentPreset('teal', 'زمردي لمسات', Color(0xFF0D9488)),
    AccentPreset('green', 'أخضر', Color(0xFF16A34A)),
    AccentPreset('amber', 'عنبر دافئ', Color(0xFFD97706)),
    AccentPreset('purple', 'أرجواني', Color(0xFF7C3AED)),
  ];

  static Color colorForKey(String key) {
    for (final p in all) {
      if (p.key == key) return p.color;
    }
    return all.first.color;
  }
}

class DisplaySettings {
  final CardDensity cardDensity;
  final OrderSortMode sortMode;
  final ItemsViewMode itemsViewMode;
  final double fontScale;
  final String accentKey;
  final bool showBalanceCard;
  final bool showDashboardStatsGrid;
  final bool showInlineItems;
  final int maxInlineItems; // 3, 5, or 999 (all)
  final bool showInlinePrepCheckboxes;
  final bool showItemPrices;
  final bool showOrderImagesInCard;
  final bool showOrderNotesInCard;
  final bool showQuickContactButtons;
  final bool showSmsButton;
  final bool showCopyablePhone;
  final bool showQuickStatusButtons;
  final bool showModificationsBanner;
  final bool showOrderDate;
  final bool hideDeliveredByDefault;
  final bool enableOrderNotifications;
  final bool enableOrderChangePopup;
  final bool showRouteMapButton;
  final bool showDeliveryTimeBadge;

  const DisplaySettings({
    this.cardDensity = CardDensity.detailed,
    this.sortMode = OrderSortMode.newest,
    this.itemsViewMode = ItemsViewMode.table,
    this.fontScale = 1.0,
    this.accentKey = 'blue',
    this.showBalanceCard = true,
    this.showDashboardStatsGrid = true,
    this.showInlineItems = true,
    this.maxInlineItems = 3,
    this.showInlinePrepCheckboxes = true,
    this.showItemPrices = true,
    this.showOrderImagesInCard = true,
    this.showOrderNotesInCard = true,
    this.showQuickContactButtons = true,
    this.showSmsButton = true,
    this.showCopyablePhone = true,
    this.showQuickStatusButtons = true,
    this.showModificationsBanner = true,
    this.showOrderDate = true,
    this.hideDeliveredByDefault = false,
    this.enableOrderNotifications = true,
    this.enableOrderChangePopup = true,
    this.showRouteMapButton = true,
    this.showDeliveryTimeBadge = true,
  });

  Color get accentColor => AccentPreset.colorForKey(accentKey);

  DisplaySettings copyWith({
    CardDensity? cardDensity,
    OrderSortMode? sortMode,
    ItemsViewMode? itemsViewMode,
    double? fontScale,
    String? accentKey,
    bool? showBalanceCard,
    bool? showDashboardStatsGrid,
    bool? showInlineItems,
    int? maxInlineItems,
    bool? showInlinePrepCheckboxes,
    bool? showItemPrices,
    bool? showOrderImagesInCard,
    bool? showOrderNotesInCard,
    bool? showQuickContactButtons,
    bool? showSmsButton,
    bool? showCopyablePhone,
    bool? showQuickStatusButtons,
    bool? showModificationsBanner,
    bool? showOrderDate,
    bool? hideDeliveredByDefault,
    bool? enableOrderNotifications,
    bool? enableOrderChangePopup,
    bool? showRouteMapButton,
    bool? showDeliveryTimeBadge,
  }) {
    return DisplaySettings(
      cardDensity: cardDensity ?? this.cardDensity,
      sortMode: sortMode ?? this.sortMode,
      itemsViewMode: itemsViewMode ?? this.itemsViewMode,
      fontScale: fontScale ?? this.fontScale,
      accentKey: accentKey ?? this.accentKey,
      showBalanceCard: showBalanceCard ?? this.showBalanceCard,
      showDashboardStatsGrid: showDashboardStatsGrid ?? this.showDashboardStatsGrid,
      showInlineItems: showInlineItems ?? this.showInlineItems,
      maxInlineItems: maxInlineItems ?? this.maxInlineItems,
      showInlinePrepCheckboxes: showInlinePrepCheckboxes ?? this.showInlinePrepCheckboxes,
      showItemPrices: showItemPrices ?? this.showItemPrices,
      showOrderImagesInCard: showOrderImagesInCard ?? this.showOrderImagesInCard,
      showOrderNotesInCard: showOrderNotesInCard ?? this.showOrderNotesInCard,
      showQuickContactButtons: showQuickContactButtons ?? this.showQuickContactButtons,
      showSmsButton: showSmsButton ?? this.showSmsButton,
      showCopyablePhone: showCopyablePhone ?? this.showCopyablePhone,
      showQuickStatusButtons: showQuickStatusButtons ?? this.showQuickStatusButtons,
      showModificationsBanner: showModificationsBanner ?? this.showModificationsBanner,
      showOrderDate: showOrderDate ?? this.showOrderDate,
      hideDeliveredByDefault: hideDeliveredByDefault ?? this.hideDeliveredByDefault,
      enableOrderNotifications: enableOrderNotifications ?? this.enableOrderNotifications,
      enableOrderChangePopup: enableOrderChangePopup ?? this.enableOrderChangePopup,
      showRouteMapButton: showRouteMapButton ?? this.showRouteMapButton,
      showDeliveryTimeBadge: showDeliveryTimeBadge ?? this.showDeliveryTimeBadge,
    );
  }

  Map<String, dynamic> toJson() => {
        'card_density': cardDensity.name,
        'sort_mode': sortMode.name,
        'items_view_mode': itemsViewMode.name,
        'font_scale': fontScale,
        'accent_key': accentKey,
        'show_balance_card': showBalanceCard,
        'show_dashboard_stats_grid': showDashboardStatsGrid,
        'show_inline_items': showInlineItems,
        'max_inline_items': maxInlineItems,
        'show_inline_prep_checkboxes': showInlinePrepCheckboxes,
        'show_item_prices': showItemPrices,
        'show_order_images_in_card': showOrderImagesInCard,
        'show_order_notes_in_card': showOrderNotesInCard,
        'show_quick_contact_buttons': showQuickContactButtons,
        'show_sms_button': showSmsButton,
        'show_copyable_phone': showCopyablePhone,
        'show_quick_status_buttons': showQuickStatusButtons,
        'show_modifications_banner': showModificationsBanner,
        'show_order_date': showOrderDate,
        'hide_delivered_by_default': hideDeliveredByDefault,
        'enable_order_notifications': enableOrderNotifications,
        'enable_order_change_popup': enableOrderChangePopup,
        'show_route_map_button': showRouteMapButton,
        'show_delivery_time_badge': showDeliveryTimeBadge,
      };

  factory DisplaySettings.fromJson(Map<String, dynamic> json) {
    CardDensity parseDensity(String? v) {
      for (final d in CardDensity.values) {
        if (d.name == v) return d;
      }
      return CardDensity.detailed;
    }

    OrderSortMode parseSort(String? v) {
      for (final s in OrderSortMode.values) {
        if (s.name == v) return s;
      }
      return OrderSortMode.newest;
    }

    ItemsViewMode parseItemsMode(String? v) {
      for (final m in ItemsViewMode.values) {
        if (m.name == v) return m;
      }
      return ItemsViewMode.table;
    }

    final scale = (json['font_scale'] is num) ? (json['font_scale'] as num).toDouble() : 1.0;

    return DisplaySettings(
      cardDensity: parseDensity(json['card_density']?.toString()),
      sortMode: parseSort(json['sort_mode']?.toString()),
      itemsViewMode: parseItemsMode(json['items_view_mode']?.toString()),
      fontScale: scale.clamp(0.85, 1.3),
      accentKey: (json['accent_key'] ?? 'blue').toString(),
      showBalanceCard: json['show_balance_card'] != false,
      showDashboardStatsGrid: json['show_dashboard_stats_grid'] != false,
      showInlineItems: json['show_inline_items'] != false,
      maxInlineItems: (json['max_inline_items'] is num) ? (json['max_inline_items'] as num).toInt() : 3,
      showInlinePrepCheckboxes: json['show_inline_prep_checkboxes'] != false,
      showItemPrices: json['show_item_prices'] != false,
      showOrderImagesInCard: json['show_order_images_in_card'] != false,
      showOrderNotesInCard: json['show_order_notes_in_card'] != false,
      showQuickContactButtons: json['show_quick_contact_buttons'] != false,
      showSmsButton: json['show_sms_button'] != false,
      showCopyablePhone: json['show_copyable_phone'] != false,
      showQuickStatusButtons: json['show_quick_status_buttons'] != false,
      showModificationsBanner: json['show_modifications_banner'] != false,
      showOrderDate: json['show_order_date'] != false,
      hideDeliveredByDefault: json['hide_delivered_by_default'] == true,
      enableOrderNotifications: json['enable_order_notifications'] != false,
      enableOrderChangePopup: json['enable_order_change_popup'] != false,
      showRouteMapButton: json['show_route_map_button'] != false,
      showDeliveryTimeBadge: json['show_delivery_time_badge'] != false,
    );
  }
}
