import 'package:liquid_flutter/liquid_flutter.dart';

class LdSubmitState<T> {
  LdSubmitState({
    required LdSubmitStateType type,
    LdException? error,
    T? result,
    this.cancelled = false,
  })  : _type = type,
        _error = error,
        _result = result;

  final LdSubmitStateType _type;
  final LdException? _error;
  final T? _result;

  /// The type of the submit state.
  LdSubmitStateType get type => _type;

  /// The error that occurred during the submit action.
  LdException? get error => _error;

  /// The result of the submit action. Only is not null if [type] is
  /// [LdSubmitStateType.success].
  T? get result => _result;

  /// Whether this idle state is the result of cancelling an in-flight action
  /// rather than completing it or resetting the controller.
  ///
  /// Always `false` for states that are not [LdSubmitStateType.idle].
  final bool cancelled;

  @override
  String toString() {
    return "LdSubmitState( \n"
        "type: $_type, \n"
        "error: $_error, \n"
        "cancelled: $cancelled, \n"
        "result: $_result)";
  }

  LdSubmitState<T> copyWith({
    LdSubmitStateType? type,
    LdException? error,
    T? result,
    bool? cancelled,
  }) {
    return LdSubmitState<T>(
      type: type ?? _type,
      error: error ?? _error,
      result: result ?? _result,
      cancelled: cancelled ?? this.cancelled,
    );
  }
}
