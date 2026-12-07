import 'liquid_log_level.dart';

/// A structured, semantic interaction event.
///
/// [resolvedMessage] renders a stable English message from the interaction's
/// component type, identity, action, and value. Events without a
/// [componentId] have no stable identity and are skipped by
/// [LiquidLogger.interaction].
class LiquidLogInteraction {
  /// Creates an interaction event.
  LiquidLogInteraction({
    required this.action,
    this.componentType,
    this.componentId,
    this.route,
    this.value,
    Map<String, Object?> attributes = const {},
    this.level = LiquidLogLevel.info,
    this.category = 'interaction',
    this.message,
  }) : attributes = Map.unmodifiable(attributes);

  /// The action that occurred, such as `pressed`, `changed`, or `selected`.
  final String action;

  /// The component type, such as `button` or `select`.
  final String? componentType;

  /// The stable component identity.
  final String? componentId;

  /// The route associated with the interaction, if any.
  final String? route;

  /// The string value associated with the interaction, if any.
  final String? value;

  /// Structured extras, exposed as an immutable map.
  final Map<String, Object?> attributes;

  /// The level used when the interaction is recorded.
  final LiquidLogLevel level;

  /// The category used when the interaction is recorded.
  final String category;

  /// An optional message that replaces the generated [resolvedMessage].
  final String? message;

  /// The stable English message for this interaction.
  ///
  /// With a value: `<Type> "<id>" <action> "<value>"`. Without a value:
  /// `<Type> "<id>" <action>`. [message] overrides the generated form.
  String get resolvedMessage {
    final override = message;
    if (override != null) {
      return override;
    }

    final type = _humanizedComponentType(componentType);
    final id = componentId;
    if (id == null) {
      return '$type $action';
    }
    if (value == null) {
      return '$type "$id" $action';
    }
    return '$type "$id" $action "$value"';
  }
}

const Map<String, String> _humanizedComponentTypes = {
  'button': 'Button',
  'select': 'Select',
  'choose': 'Choose',
  'appBarAction': 'App bar action',
  'navigationRail': 'Navigation rail',
  'listItem': 'List item',
  'contextMenu': 'Context menu item',
  'route': 'Route',
  'modal': 'Modal',
  'monkey': 'Master-detail',
  'submit': 'Submit',
  'input': 'Input',
  'checkbox': 'Checkbox',
  'radio': 'Radio',
  'switch': 'Switch',
  'toggle': 'Toggle',
};

String _humanizedComponentType(String? componentType) {
  if (componentType == null) {
    return 'Component';
  }
  return _humanizedComponentTypes[componentType] ?? 'Component';
}
