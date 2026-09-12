import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/operational_message_error_mapper.dart';
import '../../domain/entities/operational_message.dart';
import '../../domain/repositories/deliveries_repository.dart';
import 'courier_dashboard_viewmodel.dart';

final operationalMessageComposerProvider =
    NotifierProvider.family<
      OperationalMessageComposerViewModel,
      OperationalMessageComposerState,
      String
    >(OperationalMessageComposerViewModel.new);

enum OperationalMessageSendStatus { idle, sending, success, error }

@immutable
class OperationalMessageComposerState {
  const OperationalMessageComposerState({
    this.selectedType,
    this.text = '',
    this.sendStatus = OperationalMessageSendStatus.idle,
    this.failure,
    this.lastSent,
  });

  final OperationalMessageType? selectedType;
  final String text;
  final OperationalMessageSendStatus sendStatus;
  final OperationalMessageException? failure;
  final OperationalMessage? lastSent;

  bool get isSending => sendStatus == OperationalMessageSendStatus.sending;

  bool get canSubmit {
    final type = selectedType;
    if (type == null || isSending) return false;
    return !type.requiresText || text.trim().isNotEmpty;
  }

  OperationalMessageComposerState copyWith({
    Object? selectedType = _unset,
    String? text,
    OperationalMessageSendStatus? sendStatus,
    Object? failure = _unset,
    Object? lastSent = _unset,
  }) {
    return OperationalMessageComposerState(
      selectedType: identical(selectedType, _unset)
          ? this.selectedType
          : selectedType as OperationalMessageType?,
      text: text ?? this.text,
      sendStatus: sendStatus ?? this.sendStatus,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as OperationalMessageException?,
      lastSent: identical(lastSent, _unset)
          ? this.lastSent
          : lastSent as OperationalMessage?,
    );
  }
}

const Object _unset = Object();

class OperationalMessageComposerViewModel
    extends FamilyNotifier<OperationalMessageComposerState, String> {
  @override
  OperationalMessageComposerState build(String arg) {
    return const OperationalMessageComposerState();
  }

  void selectType(OperationalMessageType? type) {
    if (state.isSending || type == state.selectedType) return;
    state = state.copyWith(
      selectedType: type,
      text: type?.requiresText == true ? state.text : '',
      sendStatus: OperationalMessageSendStatus.idle,
      failure: null,
      lastSent: null,
    );
  }

  void updateText(String value) {
    if (state.isSending) return;
    final limited = value.length > 300 ? value.substring(0, 300) : value;
    state = state.copyWith(
      text: limited,
      sendStatus: OperationalMessageSendStatus.idle,
      failure: null,
      lastSent: null,
    );
  }

  Future<bool> send() async {
    final current = state;
    if (current.isSending) return false;

    final type = current.selectedType;
    if (type == null) {
      state = current.copyWith(
        sendStatus: OperationalMessageSendStatus.error,
        failure: const OperationalMessageException(
          'Selecciona un mensaje para continuar.',
          failure: OperationalMessageFailure.validation,
        ),
      );
      return false;
    }
    final text = current.text.trim();
    if (type.requiresText && text.isEmpty) {
      state = current.copyWith(
        sendStatus: OperationalMessageSendStatus.error,
        failure: const OperationalMessageException(
          'Escribe un mensaje antes de enviarlo.',
          failure: OperationalMessageFailure.validation,
        ),
      );
      return false;
    }
    if (type.requiresText && text.length > 300) {
      state = current.copyWith(
        sendStatus: OperationalMessageSendStatus.error,
        failure: const OperationalMessageException(
          'El mensaje no puede superar los 300 caracteres.',
          failure: OperationalMessageFailure.validation,
        ),
      );
      return false;
    }

    state = current.copyWith(
      sendStatus: OperationalMessageSendStatus.sending,
      failure: null,
      lastSent: null,
    );
    try {
      final message = await ref
          .read(deliveriesRepositoryProvider)
          .sendOperationalMessage(
            orderId: arg,
            type: type,
            text: type.requiresText ? text : null,
          );
      state = state.copyWith(
        selectedType: null,
        text: '',
        sendStatus: OperationalMessageSendStatus.success,
        lastSent: message,
        failure: null,
      );
      return true;
    } catch (error) {
      state = state.copyWith(
        sendStatus: OperationalMessageSendStatus.error,
        failure: operationalMessageExceptionFrom(error),
      );
      return false;
    }
  }

  void clearResult() {
    state = state.copyWith(
      sendStatus: OperationalMessageSendStatus.idle,
      failure: null,
      lastSent: null,
    );
  }
}
