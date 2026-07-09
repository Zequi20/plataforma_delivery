import 'package:flutter/foundation.dart';

@immutable
class CourierShift {
  const CourierShift({
    required this.isOnline,
    required this.todayDeliveries,
    required this.todayEarnings,
    required this.currency,
    this.acceptanceRate,
    this.rating,
    this.activeMinutes,
    this.currentZone,
  });

  final bool isOnline;
  final int todayDeliveries;
  final double todayEarnings;
  final String currency;
  final double? acceptanceRate;
  final double? rating;
  final int? activeMinutes;
  final String? currentZone;

  CourierShift copyWith({
    bool? isOnline,
    int? todayDeliveries,
    double? todayEarnings,
    String? currency,
    double? acceptanceRate,
    double? rating,
    int? activeMinutes,
    String? currentZone,
  }) {
    return CourierShift(
      isOnline: isOnline ?? this.isOnline,
      todayDeliveries: todayDeliveries ?? this.todayDeliveries,
      todayEarnings: todayEarnings ?? this.todayEarnings,
      currency: currency ?? this.currency,
      acceptanceRate: acceptanceRate ?? this.acceptanceRate,
      rating: rating ?? this.rating,
      activeMinutes: activeMinutes ?? this.activeMinutes,
      currentZone: currentZone ?? this.currentZone,
    );
  }
}
