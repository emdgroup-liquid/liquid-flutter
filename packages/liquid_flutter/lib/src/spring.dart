import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

class LdSpringState {
  final double position;
  final double force;
  final double velocity;
  final bool isMoving;
  LdSpringState({
    required this.position,
    required this.force,
    required this.velocity,
    required this.isMoving,
  });
}

class LdSpring extends StatefulWidget {
  // Constants
  final double mass;
  final double springConstant;
  final double dampingCoefficient;
  final double position;
  final double initialPosition;
  final bool paused;

  /// If true, the spring will not be animated and the position will be set to the target position.
  final bool overriden;

  final Widget? child;

  final void Function(BuildContext context, LdSpringState state)? onAnimationEnd;

  final Widget Function(
    BuildContext context,
    LdSpringState state,
    Widget? child,
  ) builder;

  const LdSpring({
    super.key,
    this.mass = 5,
    this.springConstant = 10,
    this.dampingCoefficient = 9,
    required this.builder,
    this.paused = false,
    this.position = 1.0,
    this.initialPosition = 1.0,
    this.overriden = false,
    this.onAnimationEnd,
    this.child,
  });

  @override
  State<LdSpring> createState() => _LdSpringState();
}

class _Spring {
  // Time step for the simulation
  double timeStep = 0.01 / timeDilation;

  double springConstant;
  double dampingCoefficient;
  double mass;
  double targetPosition;

  _Spring({
    this.springConstant = 10,
    this.dampingCoefficient = 9,
    this.position = 1.0,
    this.targetPosition = 1.0,
    this.mass = 5,
  });

  bool get active => force.abs() > 0.001 || velocity.abs() > 0.001;

  // State variables
  double position = 1.0;
  double velocity = 0.0;
  double acceleration = 0.0;

  double get springForce => -springConstant * (position - targetPosition);

  double get dampingForce => -dampingCoefficient * velocity;

  double get force => springForce + dampingForce;

  // 16ms is the time for one frame
  final oneFrameElapsed = 16;

  void update([int? elapsedMs]) {
    // Use elapsed time if provided, otherwise fall back to fixed timeStep

    final elapsed = elapsedMs ?? 16;

    final frames = elapsed / oneFrameElapsed;

    for (var i = 0; i < frames; i++) {
      // Update acceleration
      acceleration = force / mass;

      // Update velocity and position using Euler's method
      velocity += acceleration * timeStep;
      position += velocity * timeStep;
    }

    if (!active) {
      position = targetPosition;
    }
  }

  LdSpringState get state => LdSpringState(
        position: position,
        force: force,
        velocity: velocity,
        isMoving: active,
      );
}

class _LdSpringState extends State<LdSpring> with SingleTickerProviderStateMixin {
  late final _Spring _spring = _Spring(
    springConstant: widget.springConstant,
    dampingCoefficient: widget.dampingCoefficient,
    mass: widget.mass,
    position: widget.initialPosition,
    targetPosition: widget.position,
  );

  @override
  didUpdateWidget(oldWidget) {
    super.didUpdateWidget(oldWidget);

    _spring.targetPosition = widget.position;
    _spring.mass = widget.mass;
    _spring.springConstant = widget.springConstant;
    _spring.dampingCoefficient = widget.dampingCoefficient;

    if (widget.overriden) {
      _spring.position = widget.position;
    }

    if (oldWidget.position != widget.position) {
      if (ldDisableAnimations || widget.overriden) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (widget.onAnimationEnd != null && mounted) {
            widget.onAnimationEnd!(
              context,
              LdSpringState(
                position: widget.position,
                force: 0,
                velocity: 0,
                isMoving: false,
              ),
            );
          }
        });
      }
    }

    _syncTicker();

    if (oldWidget.child != widget.child) {
      setState(() {});
    }
  }

  Ticker? _ticker;

  bool get _shouldTick => !ldDisableAnimations && !widget.paused && !widget.overriden && _spring.active;

  void _syncTicker() {
    if (_shouldTick) {
      _ticker ??= createTicker(_onTick);
      if (_ticker?.isActive != true) {
        _ticker!.start();
      }
      return;
    }
    if (_ticker?.isActive == true) {
      _ticker!.stop();
    }
  }

  void _onTick(Duration elapsed) {
    update(elapsed.inMilliseconds);
    if (mounted) {
      setState(() {});
    }
  }

  void update([int? elapsedTime]) {
    if (widget.paused) {
      _ticker?.stop();
      return;
    }
    _spring.update(elapsedTime);
    if (!_spring.active) {
      if (widget.onAnimationEnd != null) {
        widget.onAnimationEnd!(
          context,
          _spring.state,
        );
      }
      _ticker?.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ldDisableAnimations || widget.overriden) {
      return widget.builder(
        context,
        LdSpringState(
          position: widget.position,
          force: 0,
          velocity: 0,
          isMoving: false,
        ),
        widget.child,
      );
    }

    return widget.builder(
      context,
      _spring.state,
      widget.child,
    );
  }
}

class LdChainedSprings extends StatefulWidget {
  final int count;
  final double mass;
  final double springConstant;
  final double dampingCoefficient;
  final double initialPosition;
  final double targetPosition;
  final bool reversed;

  /// If true, the springs jump to [targetPosition] without animating.
  final bool overriden;

  final Function(BuildContext context, List<LdSpringState> states)? onAnimationEnd;

  final Widget? child;

  final Widget Function(
    BuildContext context,
    List<LdSpringState> states,
    Widget? child,
  ) builder;

  const LdChainedSprings({
    super.key,
    this.count = 5,
    this.mass = 5,
    this.springConstant = 10,
    this.dampingCoefficient = 9,
    required this.builder,
    this.reversed = false,
    this.initialPosition = 1.0,
    this.targetPosition = 1.0,
    this.overriden = false,
    this.onAnimationEnd,
    this.child,
  });

  @override
  State<LdChainedSprings> createState() => _LdChainedSpringsState();
}

class _LdChainedSpringsState extends State<LdChainedSprings> with SingleTickerProviderStateMixin {
  late final List<_Spring> _springs = [];

  Ticker? _ticker;

  @override
  void initState() {
    _createSprings();

    super.initState();
    _syncChainedTicker();
  }

  void _createSprings() {
    if (_springs.length == widget.count) {
      return;
    }

    if (_springs.length > widget.count) {
      _springs.removeRange(widget.count, _springs.length);
    }

    if (_springs.length < widget.count) {
      _springs.addAll(List.generate(widget.count - _springs.length, (index) {
        return _Spring(
          springConstant: widget.springConstant,
          dampingCoefficient: widget.dampingCoefficient,
          mass: widget.mass,
          position: widget.initialPosition,
          targetPosition: widget.targetPosition,
        );
      }));
    }
  }

  @override
  void didUpdateWidget(covariant LdChainedSprings oldWidget) {
    if (oldWidget.count != widget.count) {
      _createSprings();
    }

    if (_springs.isNotEmpty) {
      if (!widget.reversed) {
        _springs[0].targetPosition = widget.targetPosition;
      } else {
        _springs[_springs.length - 1].targetPosition = widget.targetPosition;
      }
    }

    for (var i = 0; i < _springs.length; i++) {
      _springs[i].mass = widget.mass;
      _springs[i].springConstant = widget.springConstant;
      _springs[i].dampingCoefficient = widget.dampingCoefficient;
    }

    if (widget.overriden) {
      for (final spring in _springs) {
        spring.position = widget.targetPosition;
        spring.velocity = 0;
      }
    }

    if (oldWidget.child != widget.child) {
      setState(() {});
    }

    super.didUpdateWidget(oldWidget);
    _syncChainedTicker();
  }

  bool get _chainedShouldTick => !ldDisableAnimations && !widget.overriden && _springs.any((spring) => spring.active);

  void _syncChainedTicker() {
    if (_chainedShouldTick) {
      _ticker ??= createTicker(_onChainedTick);
      if (_ticker?.isActive != true) {
        _ticker!.start();
      }
      return;
    }
    if (_ticker?.isActive == true) {
      _ticker!.stop();
    }
  }

  void _onChainedTick(Duration elapsed) {
    update(elapsed.inMilliseconds);
    if (mounted) {
      setState(() {});
    }
  }

  void update([int? elapsedMs]) {
    if (_springs.isEmpty) {
      _ticker?.stop();
      return;
    }

    if (!widget.reversed) {
      for (var i = 0; i < _springs.length; i++) {
        _springs[i].update(elapsedMs);
        if (i < _springs.length - 1) {
          _springs[i + 1].targetPosition = _springs[i].position;
        }
      }
    } else {
      for (var i = _springs.length - 1; i >= 0; i--) {
        _springs[i].update(elapsedMs);
        if (i > 0) {
          _springs[i - 1].targetPosition = _springs[i].position;
        }
      }
    }

    if (!_springs.any((spring) => spring.active)) {
      _ticker?.stop();
      if (widget.onAnimationEnd != null) {
        widget.onAnimationEnd!(
          context,
          _springs.map((spring) {
            return spring.state;
          }).toList(),
        );
      }
    }
  }

  @override
  dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ldDisableAnimations || widget.overriden) {
      return widget.builder(
        context,
        _springs.map((spring) {
          return LdSpringState(
            position: widget.targetPosition,
            force: 0,
            velocity: 0,
            isMoving: false,
          );
        }).toList(),
        widget.child,
      );
    }

    return widget.builder(
      context,
      _springs.map((spring) {
        return LdSpringState(
          position: spring.position,
          force: spring.force,
          velocity: spring.velocity,
          isMoving: _ticker?.isActive ?? false,
        );
      }).toList(),
      widget.child,
    );
  }
}
