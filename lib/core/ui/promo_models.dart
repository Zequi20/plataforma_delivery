enum PromoType { campaign, discount, benefit, announcement }

enum PromoActionType { commerce, category, service, url, screen, none }

class PromoAction {
  const PromoAction({required this.type, this.value});
  final PromoActionType type;
  final String? value;
}

class PromoData {
  const PromoData({
    required this.id,
    this.title,
    this.description,
    this.imageUrl,
    this.ctaLabel,
    this.type = PromoType.campaign,
    this.action = const PromoAction(type: PromoActionType.none),
    this.enabled = true,
  });
  final String id;
  final String? title;
  final String? description;
  final String? imageUrl;
  final String? ctaLabel;
  final PromoType type;
  final PromoAction action;
  final bool enabled;

  /// Whether this promotion has something meaningful to show.
  ///
  /// Keeping this decision in the model lets every placement collapse to a
  /// zero-size widget when a remote campaign is disabled or incomplete,
  /// instead of leaving a blank card and a reserved gap in the layout.
  bool get hasContent {
    if (!enabled) return false;
    return (title?.trim().isNotEmpty ?? false) ||
        (description?.trim().isNotEmpty ?? false) ||
        (imageUrl?.trim().isNotEmpty ?? false) ||
        action.type != PromoActionType.none;
  }
}
