import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/fake_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_location.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';

void main() {
  test('custom delivery price starts pending and can be confirmed', () async {
    const delivery = DeliveryTask(
      id: 'custom-1',
      code: '#custom-1',
      status: DeliveryTaskStatus.assigned,
      merchantName: 'Negocio externo',
      customerName: 'Cliente',
      pickup: DeliveryLocation(address: 'Origen'),
      dropoff: DeliveryLocation(address: 'Destino'),
      itemsCount: 1,
      currency: 'PYG',
      version: 0,
      isCustom: true,
      productDescription: 'Una estufa',
      contactPhone: '+595981123456',
      estimatedDeliveryCost: 12000,
      priceStatus: 'PENDING',
    );

    expect(delivery.isPriceConfirmed, isFalse);
    final confirmed = delivery.copyWith(
      finalTotal: 350000,
      priceStatus: 'CONFIRMED',
      version: 1,
    );

    expect(confirmed.isPriceConfirmed, isTrue);
    expect(confirmed.finalTotal, 350000);
  });

  test('fake repository confirms a seeded custom delivery price', () async {
    final repository = FakeDeliveriesRepository(artificialDelay: Duration.zero);
    final snapshot = await repository.loadDashboard();
    final delivery = snapshot.assignedDeliveries.firstWhere(
      (item) => item.isCustom,
    );

    final confirmed = await repository.confirmCustomPrice(
      orderId: delivery.id,
      total: 250000,
      expectedVersion: delivery.version ?? 0,
    );

    expect(confirmed.finalTotal, 250000);
    expect(confirmed.isPriceConfirmed, isTrue);
  });
}
