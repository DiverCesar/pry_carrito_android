import 'package:flutter/material.dart';

import '../../core/theme/htmlstore_colors.dart';

class MetallicSheenOverlay extends StatefulWidget {
  const MetallicSheenOverlay({
    super.key,
    required this.child,
    this.continuous = false,
    this.active = false,
    this.duration = const Duration(milliseconds: 1400),
  });

  final Widget child;
  final bool continuous;
  final bool active;
  final Duration duration;

  @override
  State<MetallicSheenOverlay> createState() => _MetallicSheenOverlayState();
}

class _MetallicSheenOverlayState extends State<MetallicSheenOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    if (widget.continuous) {
      _controller.repeat();
    } else if (widget.active) {
      _controller.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant MetallicSheenOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.continuous && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.continuous && widget.active && !oldWidget.active) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final highlight = context.storeColors.sheenHighlight;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final showSweep = widget.continuous || _controller.isAnimating;
        if (!showSweep) {
          return child!;
        }
        final slide = -1.2 + (_controller.value * 2.4);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(slide - 0.6, -0.4),
              end: Alignment(slide + 0.6, 0.4),
              colors: [
                Colors.transparent,
                highlight,
                Colors.transparent,
              ],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}
