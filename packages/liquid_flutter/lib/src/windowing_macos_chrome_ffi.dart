// Removes the native title bar from a macOS satellite dialog window.
//
// Flutter's `SatelliteWindowController` creates an `NSPanel` with a standard
// utility title bar and traffic-light buttons. Dialogs should look like
// content panels instead, while the satellite stays modeless so the parent
// window's modal barrier remains clickable. The window chrome is adjusted
// through Objective-C messaging on the window handle exposed by Flutter's
// macOS window controller.

import 'dart:ffi';

typedef _SelRegisterNative = Pointer<Void> Function(Pointer<Uint8>);
typedef _SelRegister = Pointer<Void> Function(Pointer<Uint8>);
typedef _ObjcGetClassNative = Pointer<Void> Function(Pointer<Uint8>);
typedef _ObjcGetClass = Pointer<Void> Function(Pointer<Uint8>);
typedef _MallocNative = Pointer<Uint8> Function(IntPtr);
typedef _Malloc = Pointer<Uint8> Function(int);
typedef _FreeNative = Void Function(Pointer<Uint8>);
typedef _Free = void Function(Pointer<Uint8>);

typedef _SendVoidNative = Void Function(Pointer<Void>, Pointer<Void>);
typedef _SendVoid = void Function(Pointer<Void>, Pointer<Void>);
typedef _SendUintNative = Uint64 Function(Pointer<Void>, Pointer<Void>);
typedef _SendUint = int Function(Pointer<Void>, Pointer<Void>);
typedef _SendObjectNative = Pointer<Void> Function(Pointer<Void>, Pointer<Void>);
typedef _SendObject = Pointer<Void> Function(Pointer<Void>, Pointer<Void>);
typedef _SendVoidBoolNative = Void Function(Pointer<Void>, Pointer<Void>, Int8);
typedef _SendVoidBool = void Function(Pointer<Void>, Pointer<Void>, int);
typedef _SendVoidUintNative = Void Function(Pointer<Void>, Pointer<Void>, Uint64);
typedef _SendVoidUint = void Function(Pointer<Void>, Pointer<Void>, int);
typedef _SendVoidLongNative = Void Function(Pointer<Void>, Pointer<Void>, Int64);
typedef _SendVoidLong = void Function(Pointer<Void>, Pointer<Void>, int);
typedef _SendVoidObjectNative = Void Function(Pointer<Void>, Pointer<Void>, Pointer<Void>);
typedef _SendVoidObject = void Function(Pointer<Void>, Pointer<Void>, Pointer<Void>);
typedef _SendObjectLongNative = Pointer<Void> Function(Pointer<Void>, Pointer<Void>, Int64);
typedef _SendObjectLong = Pointer<Void> Function(Pointer<Void>, Pointer<Void>, int);
typedef _SendBoolSelectorNative = Int8 Function(Pointer<Void>, Pointer<Void>, Pointer<Void>);
typedef _SendBoolSelector = int Function(Pointer<Void>, Pointer<Void>, Pointer<Void>);

const int _windowStyleMaskTitled = 1 << 0;
const int _windowStyleMaskClosable = 1 << 1;
const int _windowStyleMaskFullSizeContentView = 1 << 15;

const int _windowTitleVisibilityHidden = 1;
const int _windowTitlebarSeparatorStyleNone = 0;

const int _windowButtonClose = 0;
const int _windowButtonMiniaturize = 1;
const int _windowButtonZoom = 2;

void configureNativeModalWindow(Object controller) {
  final dynamic value = controller;
  final Pointer<Void> windowHandle;
  try {
    final Object? raw = value.windowHandle;
    if (raw is! Pointer<Void>) {
      return;
    }
    windowHandle = raw;
  } catch (_) {
    return;
  }
  if (windowHandle == nullptr) {
    return;
  }
  try {
    _chrome ??= _MacOSWindowChrome();
    _chrome!.configure(windowHandle);
  } catch (_) {
    // Window chrome is best-effort. Keep the native dialog usable even if the
    // Objective-C runtime or a selector is unavailable.
  }
}

class _MacOSWindowChrome {
  _MacOSWindowChrome() {
    // Load AppKit explicitly so its window classes are registered even if the
    // runner has not touched them yet.
    DynamicLibrary.open('/System/Library/Frameworks/AppKit.framework/AppKit');
    final objc = DynamicLibrary.open('/usr/lib/libobjc.A.dylib');
    final process = DynamicLibrary.process();
    _selRegister = objc.lookupFunction<_SelRegisterNative, _SelRegister>('sel_registerName');
    _objcGetClass = objc.lookupFunction<_ObjcGetClassNative, _ObjcGetClass>('objc_getClass');
    _malloc = process.lookupFunction<_MallocNative, _Malloc>('malloc');
    _free = process.lookupFunction<_FreeNative, _Free>('free');
    _sendVoid = objc.lookupFunction<_SendVoidNative, _SendVoid>('objc_msgSend');
    _sendUint = objc.lookupFunction<_SendUintNative, _SendUint>('objc_msgSend');
    _sendObject = objc.lookupFunction<_SendObjectNative, _SendObject>('objc_msgSend');
    _sendVoidBool = objc.lookupFunction<_SendVoidBoolNative, _SendVoidBool>('objc_msgSend');
    _sendVoidUint = objc.lookupFunction<_SendVoidUintNative, _SendVoidUint>('objc_msgSend');
    _sendVoidLong = objc.lookupFunction<_SendVoidLongNative, _SendVoidLong>('objc_msgSend');
    _sendVoidObject = objc.lookupFunction<_SendVoidObjectNative, _SendVoidObject>('objc_msgSend');
    _sendObjectLong = objc.lookupFunction<_SendObjectLongNative, _SendObjectLong>('objc_msgSend');
    _sendBoolSelector = objc.lookupFunction<_SendBoolSelectorNative, _SendBoolSelector>('objc_msgSend');
  }

  late final _SelRegister _selRegister;
  late final _ObjcGetClass _objcGetClass;
  late final _Malloc _malloc;
  late final _Free _free;
  late final _SendVoid _sendVoid;
  late final _SendUint _sendUint;
  late final _SendObject _sendObject;
  late final _SendVoidBool _sendVoidBool;
  late final _SendVoidUint _sendVoidUint;
  late final _SendVoidLong _sendVoidLong;
  late final _SendVoidObject _sendVoidObject;
  late final _SendObjectLong _sendObjectLong;
  late final _SendBoolSelector _sendBoolSelector;
  late final Map<String, Pointer<Void>> _selectors = <String, Pointer<Void>>{};

  void configure(Pointer<Void> window) {
    final int style = _sendUint(window, _selector('styleMask'));
    final int chromeStyle =
        (style & ~_windowStyleMaskClosable) | _windowStyleMaskTitled | _windowStyleMaskFullSizeContentView;
    _sendVoidUint(window, _selector('setStyleMask:'), chromeStyle);
    _sendVoidLong(window, _selector('setTitleVisibility:'), _windowTitleVisibilityHidden);
    _sendVoidBool(window, _selector('setTitlebarAppearsTransparent:'), 1);
    final separatorSelector = _selector('setTitlebarSeparatorStyle:');
    if (_respondsToSelector(window, separatorSelector)) {
      _sendVoidLong(window, separatorSelector, _windowTitlebarSeparatorStyleNone);
    }
    for (final int button in const <int>[
      _windowButtonClose,
      _windowButtonMiniaturize,
      _windowButtonZoom,
    ]) {
      final Pointer<Void> buttonHandle = _sendObjectLong(window, _selector('standardWindowButton:'), button);
      if (buttonHandle != nullptr) {
        _sendVoidBool(buttonHandle, _selector('setHidden:'), 1);
      }
    }

    _sendVoidBool(window, _selector('setOpaque:'), 0);
    final Pointer<Uint8> nsColorName = _cString('NSColor');
    final Pointer<Void> nsColor;
    try {
      nsColor = _objcGetClass(nsColorName);
    } finally {
      _free(nsColorName);
    }
    final Pointer<Void> clearColor = _sendObject(nsColor, _selector('clearColor'));
    _sendVoidObject(window, _selector('setBackgroundColor:'), clearColor);
    _sendVoidBool(window, _selector('setMovableByWindowBackground:'), 1);

    final Pointer<Void> contentController = _sendObject(window, _selector('contentViewController'));
    if (contentController != nullptr) {
      _sendVoidObject(contentController, _selector('setBackgroundColor:'), clearColor);
    }
    _sendVoid(window, _selector('invalidateShadow'));
    _sendVoid(window, _selector('display'));
  }

  bool _respondsToSelector(Pointer<Void> object, Pointer<Void> selector) {
    return _sendBoolSelector(object, _selector('respondsToSelector:'), selector) != 0;
  }

  Pointer<Void> _selector(String name) {
    return _selectors.putIfAbsent(name, () {
      final Pointer<Uint8> cString = _cString(name);
      try {
        return _selRegister(cString);
      } finally {
        _free(cString);
      }
    });
  }

  Pointer<Uint8> _cString(String value) {
    final List<int> units = value.codeUnits;
    final Pointer<Uint8> result = _malloc(units.length + 1);
    for (int i = 0; i < units.length; i++) {
      result[i] = units[i];
    }
    result[units.length] = 0;
    return result;
  }
}

_MacOSWindowChrome? _chrome;
