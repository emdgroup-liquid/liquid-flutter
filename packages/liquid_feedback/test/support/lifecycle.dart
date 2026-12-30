import 'package:flutter/widgets.dart';

void setAppLifecycleState(AppLifecycleState state) {
  // ignore: invalid_use_of_protected_member
  WidgetsBinding.instance.handleAppLifecycleStateChanged(state);
}
