import 'package:material_ui/material_ui.dart';
import 'package:liquid/components/component_well/component_well.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

/// A row of controls whose tooltips share the app-wide warm-up state.
///
/// Hover the first button and wait for its tooltip, then move along the row:
/// while the app is warm the neighbouring tooltips appear immediately.
class LdTooltipPlaygroundDemo extends StatelessWidget {
  const LdTooltipPlaygroundDemo({super.key});

  static const _actions = ['Cut', 'Copy', 'Paste', 'Undo', 'Redo'];

  @override
  Widget build(BuildContext context) {
    return ComponentWell(
      onSurface: true,
      child: LdAutoSpace(
        children: [
          LdText.p(
            'Hover a button and wait for its tooltip. Move along the row within '
            'the warm window and the next tooltips appear immediately.',
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final action in _actions)
                LdTooltip(
                  message: action,
                  child: LdButton.outline(
                    onPressed: () {},
                    child: Text(action),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Two tooltips whose first-hover delays are configured individually.
class LdTooltipWaitDurationDemo extends StatelessWidget {
  const LdTooltipWaitDurationDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return ComponentWell(
      onSurface: true,
      child: LdAutoSpace(
        children: [
          LdText.p(
            '`waitDuration` overrides the cold delay for a single tooltip. '
            'Once the app is warm the shared warm delay still wins.',
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              LdTooltip(
                message: 'Shows after 1 second',
                waitDuration: const Duration(seconds: 1),
                child: LdButton.outline(
                  onPressed: _noop,
                  child: const Text('1 s delay'),
                ),
              ),
              LdTooltip(
                message: 'Shows after 2 seconds',
                waitDuration: const Duration(seconds: 2),
                child: LdButton.outline(
                  onPressed: _noop,
                  child: const Text('2 s delay'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

void _noop() {}
