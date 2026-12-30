part of 'checkbox.dart';

class LdCheckboxConfig {
  const LdCheckboxConfig({
    this.label,
    this.checked,
    this.onChanged,
    this.color,
    this.focusNode,
    this.size,
    this.disabled,
    this.eventKey,
    this.logEvents,
    this.captureValue,
  });

  final String? label;

  final bool? checked;

  final dynamic Function(bool)? onChanged;

  final LdColor? color;

  final FocusNode? focusNode;

  final LdSize? size;

  final bool? disabled;

  final String? eventKey;

  final bool? logEvents;

  final bool? captureValue;

  LdCheckboxConfig copyWith({
    String? label,
    bool? checked,
    dynamic Function(bool)? onChanged,
    LdColor? color,
    FocusNode? focusNode,
    LdSize? size,
    bool? disabled,
    String? eventKey,
    bool? logEvents,
    bool? captureValue,
  }) {
    return LdCheckboxConfig(
      label: label ?? this.label,
      checked: checked ?? this.checked,
      onChanged: onChanged ?? this.onChanged,
      color: color ?? this.color,
      focusNode: focusNode ?? this.focusNode,
      size: size ?? this.size,
      disabled: disabled ?? this.disabled,
      eventKey: eventKey ?? this.eventKey,
      logEvents: logEvents ?? this.logEvents,
      captureValue: captureValue ?? this.captureValue,
    );
  }

  LdCheckboxConfig merge(LdCheckboxConfig? other) {
    if (other == null) return this;
    return LdCheckboxConfig(
      label: other.label ?? this.label,
      checked: other.checked ?? this.checked,
      onChanged: other.onChanged ?? this.onChanged,
      color: other.color ?? this.color,
      focusNode: other.focusNode ?? this.focusNode,
      size: other.size ?? this.size,
      disabled: other.disabled ?? this.disabled,
      eventKey: other.eventKey ?? this.eventKey,
      logEvents: other.logEvents ?? this.logEvents,
      captureValue: other.captureValue ?? this.captureValue,
    );
  }
}

class LdCheckboxConfigProvider extends StatelessWidget {
  const LdCheckboxConfigProvider({
    required this.config,
    required this.child,
    this.ignoreParent = false,
    super.key,
  });

  final LdCheckboxConfig config;

  final Widget child;

  final bool ignoreParent;

  @override
  Widget build(BuildContext context) {
    if (ignoreParent) {
      return Provider<LdCheckboxConfig>.value(
        value: config,
        child: child,
      );
    }
    final parentConfig = Provider.of<LdCheckboxConfig?>(context, listen: true);
    final mergedConfig = parentConfig != null
        ? LdCheckboxConfig(
            label: config.label ?? parentConfig.label,
            checked: config.checked ?? parentConfig.checked,
            onChanged: config.onChanged ?? parentConfig.onChanged,
            color: config.color ?? parentConfig.color,
            focusNode: config.focusNode ?? parentConfig.focusNode,
            size: config.size ?? parentConfig.size,
            disabled: config.disabled ?? parentConfig.disabled,
            eventKey: config.eventKey ?? parentConfig.eventKey,
            logEvents: config.logEvents ?? parentConfig.logEvents,
            captureValue: config.captureValue ?? parentConfig.captureValue)
        : config;
    return Provider<LdCheckboxConfig>.value(
      value: mergedConfig,
      child: child,
    );
  }
}

class LdCheckbox extends StatelessWidget {
  const LdCheckbox({
    this.label,
    this.checked,
    this.onChanged,
    this.color,
    this.focusNode,
    this.size,
    this.disabled,
    this.eventKey,
    this.logEvents,
    this.captureValue,
    super.key,
  });

  factory LdCheckbox.fromConfig({
    required LdCheckboxConfig config,
    Key? key,
  }) {
    return LdCheckbox(
      label: config.label,
      checked: config.checked,
      onChanged: config.onChanged,
      color: config.color,
      focusNode: config.focusNode,
      size: config.size,
      disabled: config.disabled,
      eventKey: config.eventKey,
      logEvents: config.logEvents,
      captureValue: config.captureValue,
      key: key,
    );
  }

  final String? label;

  final bool? checked;

  final bool? disabled;

  final FocusNode? focusNode;

  final LdSize? size;

  final dynamic Function(bool)? onChanged;

  final LdColor? color;

  final String? eventKey;

  final bool? logEvents;

  final bool? captureValue;

  static Widget success({
    String? label,
    bool? checked,
    dynamic Function(bool)? onChanged,
    LdColor? color,
    FocusNode? focusNode,
    LdSize? size,
    bool? disabled,
    String? eventKey,
    bool? logEvents,
    bool? captureValue,
    Key? key,
  }) {
    return Builder(
      builder: (BuildContext context) => LdCheckbox(
        label: label,
        checked: checked,
        onChanged: onChanged,
        color: LdTheme.of(context).success,
        focusNode: focusNode,
        size: size,
        disabled: disabled,
        eventKey: eventKey,
        logEvents: logEvents,
        captureValue: captureValue,
        key: key,
      ),
    );
  }

  static Widget warning({
    String? label,
    bool? checked,
    dynamic Function(bool)? onChanged,
    LdColor? color,
    FocusNode? focusNode,
    LdSize? size,
    bool? disabled,
    String? eventKey,
    bool? logEvents,
    bool? captureValue,
    Key? key,
  }) {
    return Builder(
      builder: (BuildContext context) => LdCheckbox(
        label: label,
        checked: checked,
        onChanged: onChanged,
        color: LdTheme.of(context).warning,
        focusNode: focusNode,
        size: size,
        disabled: disabled,
        eventKey: eventKey,
        logEvents: logEvents,
        captureValue: captureValue,
        key: key,
      ),
    );
  }

  static Widget error({
    String? label,
    bool? checked,
    dynamic Function(bool)? onChanged,
    LdColor? color,
    FocusNode? focusNode,
    LdSize? size,
    bool? disabled,
    String? eventKey,
    bool? logEvents,
    bool? captureValue,
    Key? key,
  }) {
    return Builder(
      builder: (BuildContext context) => LdCheckbox(
        label: label,
        checked: checked,
        onChanged: onChanged,
        color: LdTheme.of(context).error,
        focusNode: focusNode,
        size: size,
        disabled: disabled,
        eventKey: eventKey,
        logEvents: logEvents,
        captureValue: captureValue,
        key: key,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = Provider.of<LdCheckboxConfig?>(context, listen: true);
    return _LdCheckboxWidget(
      label: label ?? config?.label,
      checked: checked ?? config?.checked ?? false,
      onChanged: onChanged ?? config?.onChanged,
      color: color ?? config?.color,
      focusNode: focusNode ?? config?.focusNode,
      size: size ?? config?.size ?? LdSize.m,
      disabled: disabled ?? config?.disabled ?? false,
      eventKey: eventKey ?? config?.eventKey,
      logEvents: logEvents ?? config?.logEvents,
      captureValue: captureValue ?? config?.captureValue,
    );
  }
}
