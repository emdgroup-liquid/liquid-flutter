import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'package:provider/provider.dart';

/// Provides a theme to all the components in the widget tree
/// Theme can be accessed using LdTheme.of(context)
class LdTheme extends ChangeNotifier {
  LdPalette _palette = shadDefault;
  LdPalette get palette => _palette;
  LdThemeSize _defaultSize = LdThemeSize.m;
  LdThemeSize get themeSize => _defaultSize;

  LdSizingConfig _sizingConfig = LdSizingConfig();

  LdSizingConfig get sizingConfig => _sizingConfig;

  LdFeedbackConfig _feedbackConfig = const LdFeedbackConfig();

  /// Feedback configuration. Not a visual concern, so changes do not notify
  /// theme listeners or trigger widget rebuilds.
  LdFeedbackConfig get feedbackConfig => _feedbackConfig;

  set feedbackConfig(LdFeedbackConfig config) {
    if (_feedbackConfig == config) {
      return;
    }
    _feedbackConfig = config;
  }

  LdTheme() {
    _platform = switch ((kIsWeb || kIsWasm, defaultTargetPlatform)) {
      (false, TargetPlatform.android) => LdPlatform.android,
      (false, TargetPlatform.iOS) => LdPlatform.ios,
      (false, TargetPlatform.macOS) => LdPlatform.macos,
      (false, TargetPlatform.linux) => LdPlatform.linux,
      (false, TargetPlatform.windows) => LdPlatform.windows,
      (true, TargetPlatform.android) => LdPlatform.webAndroid,
      (true, TargetPlatform.iOS) => LdPlatform.webIOS,
      (true, TargetPlatform.macOS) => LdPlatform.webMacOS,
      (true, TargetPlatform.windows) => LdPlatform.webWindows,
      (true, TargetPlatform.linux) => LdPlatform.webLinux,
      _ => LdPlatform.webUnknown,
    };
  }

  late LdPlatform _platform;

  LdPlatform get platform => _platform;

  set platform(LdPlatform platform) {
    _platform = platform;
    notifyListeners();
  }

  set sizingConfig(LdSizingConfig config) {
    _sizingConfig = config;
    notifyListeners();
  }

  /// Get the radius for a given size as a BorderRadius
  BorderRadius radius(LdSize size) {
    return BorderRadius.circular(switch (size) {
      (LdSize.xs) => _sizingConfig.radiusXS,
      (LdSize.s) => _sizingConfig.radiusS,
      (LdSize.m) => _sizingConfig.radiusM,
      (LdSize.l) => _sizingConfig.radiusL,
    });
  }

  /// Get the size of the radius for a given size as a double
  double radiusSize(LdSize size) {
    return switch (size) {
      (LdSize.xs) => _sizingConfig.radiusXS,
      (LdSize.s) => _sizingConfig.radiusS,
      (LdSize.m) => _sizingConfig.radiusM,
      (LdSize.l) => _sizingConfig.radiusL,
    };
  }

  double _screenRadius = 0;

  double get screenRadius => _screenRadius;

  set screenRadius(double radius) {
    _screenRadius = radius;
    notifyListeners();
  }

  String _fontFamily = 'Lato';

  /// Get the font family for the theme, defaults to 'Lato'
  String get fontFamily => _fontFamily;

  /// Set the font family for the theme
  set fontFamily(String newFont) {
    _fontFamily = newFont;
    notifyListeners();
  }

  String _headlineFontFamily = 'Lato';

  String get headlineFontFamily => _headlineFontFamily;

  set headlineFontFamily(String newFont) {
    _headlineFontFamily = newFont;
    notifyListeners();
  }

  String? _fontFamilyPackage = ldIncludeFontPackage ? 'liquid_flutter' : null;

  String? get fontFamilyPackage => _fontFamilyPackage;

  /// Set the font family package for the theme
  set fontFamilyPackage(String? newFontPackage) {
    _fontFamilyPackage = newFontPackage;
    notifyListeners();
  }

  /// Font family fallback list applied to every [TextStyle] built by the
  /// design system.  Defaults to `null` (system emoji font) on all platforms.
  ///
  /// The previous iOS/macOS `NotoColorEmoji` override that worked around the
  /// emoji advance-width centering bug
  /// (https://github.com/flutter/flutter/issues/119623) is no longer needed
  /// because [LdEmoji] corrects both axes optically at render time.
  List<String>? _fontFamilyFallback;

  List<String>? get fontFamilyFallback => _fontFamilyFallback;

  set fontFamilyFallback(List<String>? fallback) {
    _fontFamilyFallback = fallback;
    notifyListeners();
  }

  /// Monospace font family used for code blocks and inline code.
  /// Defaults to 'NotoSansMono' shipped with the liquid_flutter package.
  String _monoFontFamily = 'NotoSansMono';

  String get monoFontFamily => _monoFontFamily;

  set monoFontFamily(String newFont) {
    _monoFontFamily = newFont;
    notifyListeners();
  }

  /// Package that owns [monoFontFamily]. Set to `null` if the font is declared
  /// by the consuming app rather than a package.
  String? _monoFontFamilyPackage = ldIncludeFontPackage ? 'liquid_flutter' : null;

  String? get monoFontFamilyPackage => _monoFontFamilyPackage;

  set monoFontFamilyPackage(String? newPackage) {
    _monoFontFamilyPackage = newPackage;
    notifyListeners();
  }

  /// Hover delay before the first tooltip appears while the app is cold.
  ///
  /// Consumed through `TooltipThemeData.waitDuration`, so raw [Tooltip]s
  /// become polite as well.
  Duration _tooltipInitialDelay = const Duration(milliseconds: 500);

  Duration get tooltipInitialDelay => _tooltipInitialDelay;

  set tooltipInitialDelay(Duration delay) {
    _tooltipInitialDelay = delay;
    notifyListeners();
  }

  /// Hover delay for tooltips shown while the app is warm.
  ///
  /// Defaults to [Duration.zero]: once a tooltip has been shown, neighbouring
  /// tooltips appear immediately.
  Duration _tooltipWarmDelay = Duration.zero;

  Duration get tooltipWarmDelay => _tooltipWarmDelay;

  set tooltipWarmDelay(Duration delay) {
    _tooltipWarmDelay = delay;
    notifyListeners();
  }

  /// How long the app stays warm after a tooltip was dismissed.
  Duration _tooltipWarmWindow = const Duration(milliseconds: 500);

  Duration get tooltipWarmWindow => _tooltipWarmWindow;

  set tooltipWarmWindow(Duration window) {
    _tooltipWarmWindow = window;
    notifyListeners();
  }

  /// Set the default size for the theme
  void setThemeSize(LdThemeSize size) {
    _defaultSize = size;
    notifyListeners();
  }

  /// Get the balanced padding for a given size
  EdgeInsets balPad(LdSize size) {
    return EdgeInsets.symmetric(
      horizontal: themeSize.paddingSize(size.adjust(0)),
      vertical: themeSize.paddingSize(size) * (2 / 3),
    );
  }

  /// Inner padding for compact controls ([LdButton], [LdInput]) before border
  /// width is subtracted. Smaller sizes use uniform [pad]; [m] and [l] use
  /// [balPad] for a wider horizontal inset.
  EdgeInsets controlContentPadding(LdSize size) {
    return switch (size) {
      LdSize.xs || LdSize.s => balPad(size),
      LdSize.m || LdSize.l => balPad(size),
    };
  }

  /// Outer height of compact controls ([LdButton], [LdInput]) for [size].
  double controlHeight(LdSize size) {
    final lineBoxHeight = labelSize(size) * ldLineHeight(LdTextType.label, size: size);
    return controlContentPadding(size).vertical + lineBoxHeight;
  }

  /// Get the border width for a given size
  double get borderWidth {
    switch (themeSize) {
      case LdThemeSize.s:
        return 1;
      case LdThemeSize.m:
      case LdThemeSize.l:
        return 1;
    }
  }

  /// Get the size of padding for a given size as a double
  double paddingSize({LdSize size = LdSize.m}) {
    return switch (themeSize) {
      (LdThemeSize.s) => switch (size) {
          (LdSize.xs) => _sizingConfig.themeSPaddingXS,
          (LdSize.s) => _sizingConfig.themeSPaddingS,
          (LdSize.m) => _sizingConfig.themeSPaddingM,
          (LdSize.l) => _sizingConfig.themeSPaddingL,
        },
      (LdThemeSize.m) => switch (size) {
          (LdSize.xs) => _sizingConfig.themeMPaddingXS,
          (LdSize.s) => _sizingConfig.themeMPaddingS,
          (LdSize.m) => _sizingConfig.themeMPaddingM,
          (LdSize.l) => _sizingConfig.themeMPaddingL,
        },
      (LdThemeSize.l) => switch (size) {
          (LdSize.xs) => _sizingConfig.themeLPaddingXS,
          (LdSize.s) => _sizingConfig.themeLPaddingS,
          (LdSize.m) => _sizingConfig.themeLPaddingM,
          (LdSize.l) => _sizingConfig.themeLPaddingL,
        },
    };
  }

  /// Get the size of a label for a given size as a double
  double labelSize(LdSize? size) {
    return themeSize.labelSize(size ?? LdSize.m);
  }

  /// Get the size of a paragraph for a given size as a double
  double paragraphSize(LdSize? size) {
    return themeSize.paragraphSize(size ?? LdSize.m);
  }

  /// Get the size of a headline for a given size as a double
  double headlineSize(LdSize? size) {
    return themeSize.headlineSize(size ?? LdSize.m);
  }

  /// Get uniform padding for a given size
  EdgeInsets pad({LdSize size = LdSize.m}) {
    return EdgeInsets.all(themeSize.paddingSize(size));
  }

  /// Set the color palette for the theme
  void setPalette(LdPalette palette) {
    _palette = palette;
    // In case theres a component listening for theme updates
    notifyListeners();
  }

  /// Get the theme from the context. Requires a provider above the widget tree
  static LdTheme of(BuildContext context, {bool listen = false}) {
    return Provider.of<LdTheme>(context, listen: listen);
  }

  /// Returns the theme above [context], or `null` when there is no provider.
  ///
  /// Unlike [of], this never throws, so widgets can fall back to their defaults
  /// under a bare `MaterialApp`.
  ///
  /// Set [listen] to true to rebuild [context] when the theme notifies or when
  /// the provider is given a new [LdTheme] instance.
  static LdTheme? maybeOf(BuildContext context, {bool listen = false}) {
    try {
      return Provider.of<LdTheme>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  /// Whether the theme is dark or not
  bool get isDark => _palette.isDark;

  /// Get the absolute foreground color for the theme
  Color get absolute {
    if (!isDark) {
      return Colors.white;
    } else {
      return Colors.black;
    }
  }

  /// Get a neutral shade based on the theme [shade].
  Color neutralShade(int shade) {
    return palette.neutral.relative(isDark, shade);
  }

  /// get the primary color name
  LdColor get primary => _palette.primary;

  /// get the secondary color name
  LdColor get secondary => _palette.secondary;

  /// get the success color name
  LdColor get success => _palette.success;

  /// get the warning color name
  LdColor get warning => _palette.warning;

  /// get the error color name
  LdColor get error => _palette.error;

  /// Get the idle primary color
  Color get primaryColor {
    return _palette.primary.center(isDark);
  }

  /// Get the idle primary color text
  Color get primaryColorText {
    return _palette.primary.contrastingText(primaryColor);
  }

  /// Get the idle secondary color
  Color get secondaryColor {
    return _palette.secondary.center(isDark);
  }

  /// Get the idle secondary color text
  Color get secondaryColorText {
    return _palette.secondary.contrastingText(secondaryColor);
  }

  /// Get the idle error color
  Color get errorColor {
    return _palette.error.center(isDark);
  }

  /// Get the idle error color text
  Color get errorColorText {
    return _palette.error.contrastingText(errorColor);
  }

  /// Get the idle success color
  Color get successColor {
    return _palette.success.center(isDark);
  }

  /// Get the idle success color text
  Color get successColorText {
    return _palette.success.contrastingText(successColor);
  }

  /// Get the idle warning color
  Color get warningColor {
    return _palette.warning.center(isDark);
  }

  /// Get the idle warning color text
  Color get warningColorText {
    return _palette.warning.contrastingText(warningColor);
  }

  /// Get the background color for the page
  Color get background {
    return _palette.background;
  }

  /// Get the default text color, used for the main text
  Color get text {
    return _palette.text;
  }

  /// Get the muted text color, used for text that is not the main text
  Color get textMuted {
    return _palette.textMuted;
  }

  /// Get the border color, used for borders and dividers
  Color get border {
    return _palette.border;
  }

  Color get floatingBorder {
    return _palette.floatingBorder;
  }

  /// Get the stroke color
  Color get stroke {
    return _palette.stroke;
  }

  /// Get the surface color, used for backgrounds that sit above the
  /// background elevation
  Color get surface {
    return _palette.surface;
  }
}

extension LdThemeExtension on BuildContext {
  LdTheme get ld {
    return LdTheme.of(this);
  }
}
