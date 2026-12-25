import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:parking_user_app/core/app_theme.dart';
import 'package:parking_user_app/core/localizations.dart';

class DurationKnob extends StatelessWidget {
  const DurationKnob({
    super.key,
    required this.minutes,
    required this.maxMinutes,
    required this.onChanged,
    this.minMinutes = 1,
  });

  final int minutes;
  final int maxMinutes;
  final ValueChanged<int> onChanged;
  final int minMinutes;

  static const double _startAngle = math.pi * 0.75;
  static const double _sweepAngle = math.pi * 1.5;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final boundedMinutes = minutes.clamp(minMinutes, maxMinutes).toInt();
    final progress = maxMinutes <= minMinutes
        ? 0.0
        : (boundedMinutes - minMinutes) / (maxMinutes - minMinutes);
    return LayoutBuilder(
      builder: (context, constraints) {
        final dialSize = math
            .min(
              224.0,
              constraints.maxWidth.isFinite
                  ? constraints.maxWidth - 112
                  : 224.0,
            )
            .clamp(176.0, 224.0)
            .toDouble();
        return Semantics(
          label: l10n.parkingDuration,
          value: _formatDuration(l10n, boundedMinutes),
          increasedValue: _formatDuration(
            l10n,
            (boundedMinutes + 5).clamp(minMinutes, maxMinutes).toInt(),
          ),
          decreasedValue: _formatDuration(
            l10n,
            (boundedMinutes - 5).clamp(minMinutes, maxMinutes).toInt(),
          ),
          slider: true,
          onIncrease: () => onChanged(
            (boundedMinutes + 5).clamp(minMinutes, maxMinutes).toInt(),
          ),
          onDecrease: () => onChanged(
            (boundedMinutes - 5).clamp(minMinutes, maxMinutes).toInt(),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.parkingTimeLabel,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 140),
                child: Text(
                  _formatDuration(l10n, boundedMinutes),
                  key: ValueKey(boundedMinutes),
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    color: AppTheme.primaryDark,
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _DialStepButton(
                    tooltip: l10n.reduceDuration,
                    icon: Icons.remove_rounded,
                    enabled: boundedMinutes > minMinutes,
                    onPressed: () => onChanged(
                      (boundedMinutes - 5)
                          .clamp(minMinutes, maxMinutes)
                          .toInt(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (details) => _updateFromPosition(
                      details.localPosition,
                      boundedMinutes,
                      dialSize,
                    ),
                    onPanUpdate: (details) => _updateFromPosition(
                      details.localPosition,
                      boundedMinutes,
                      dialSize,
                    ),
                    onTapUp: (details) => _updateFromPosition(
                      details.localPosition,
                      boundedMinutes,
                      dialSize,
                    ),
                    child: SizedBox(
                      width: dialSize,
                      height: dialSize,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: progress),
                        duration: const Duration(milliseconds: 110),
                        curve: Curves.easeOutCubic,
                        builder: (context, animatedProgress, _) => CustomPaint(
                          painter: _DurationDialPainter(
                            progress: animatedProgress,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _DialStepButton(
                    tooltip: l10n.increaseDuration,
                    icon: Icons.add_rounded,
                    enabled: boundedMinutes < maxMinutes,
                    onPressed: () => onChanged(
                      (boundedMinutes + 5)
                          .clamp(minMinutes, maxMinutes)
                          .toInt(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${l10n.dragToAdjust} · ${l10n.fiveMinutes}',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: AppTheme.textSecondary),
              ),
              TextButton.icon(
                onPressed: () => _editDuration(context, boundedMinutes),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: Text(l10n.tapToEditDuration),
              ),
            ],
          ),
        );
      },
    );
  }

  void _updateFromPosition(Offset position, int currentMinutes, double size) {
    final center = Offset(size / 2, size / 2);
    final offset = position - center;
    if (offset.distance < size * 0.29) return;

    final angle = math.atan2(offset.dy, offset.dx);
    var angleFromStart = (angle - _startAngle) % (math.pi * 2);
    if (angleFromStart < 0) angleFromStart += math.pi * 2;
    final progress = angleFromStart <= _sweepAngle
        ? angleFromStart / _sweepAngle
        : angleFromStart - _sweepAngle <= math.pi * 2 - angleFromStart
        ? 1.0
        : 0.0;
    final nextMinutes = maxMinutes <= minMinutes
        ? minMinutes
        : minMinutes + (progress * (maxMinutes - minMinutes)).round();
    if (nextMinutes != currentMinutes) onChanged(nextMinutes);
  }

  Future<void> _editDuration(BuildContext context, int currentMinutes) async {
    final selectedMinutes = await showDialog<int>(
      context: context,
      builder: (_) => _DurationInputDialog(
        initialMinutes: currentMinutes,
        minMinutes: minMinutes,
        maxMinutes: maxMinutes,
      ),
    );
    if (selectedMinutes != null && context.mounted) {
      onChanged(selectedMinutes);
    }
  }

  String _formatDuration(AppLocalizations l10n, int value) {
    final hours = value ~/ 60;
    final remainder = value % 60;
    if (hours == 0) return '$remainder ${l10n.minuteAbbrev}';
    if (remainder == 0) return '$hours ${l10n.hourAbbrev}';
    return '$hours ${l10n.hourAbbrev} $remainder ${l10n.minuteAbbrev}';
  }
}

class _DialStepButton extends StatelessWidget {
  const _DialStepButton({
    required this.tooltip,
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: enabled ? onPressed : null,
    style: IconButton.styleFrom(
      backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.08),
      foregroundColor: AppTheme.primaryColor,
      disabledBackgroundColor: AppTheme.borderColor.withValues(alpha: 0.5),
      minimumSize: const Size(42, 42),
    ),
    icon: Icon(icon, size: 20),
  );
}

class _DurationInputDialog extends StatefulWidget {
  const _DurationInputDialog({
    required this.initialMinutes,
    required this.minMinutes,
    required this.maxMinutes,
  });

  final int initialMinutes;
  final int minMinutes;
  final int maxMinutes;

  @override
  State<_DurationInputDialog> createState() => _DurationInputDialogState();
}

class _DurationInputDialogState extends State<_DurationInputDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.initialMinutes}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.setParkingTime),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: l10n.minutes,
          helperText: l10n.durationRange(widget.minMinutes, widget.maxMinutes),
          errorText: _errorText,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final value = int.tryParse(_controller.text);
            if (value == null ||
                value < widget.minMinutes ||
                value > widget.maxMinutes) {
              setState(
                () => _errorText = l10n.invalidDurationRange(
                  widget.minMinutes,
                  widget.maxMinutes,
                ),
              );
              return;
            }
            Navigator.of(context).pop(value);
          },
          child: Text(l10n.apply),
        ),
      ],
    );
  }
}

class _DurationDialPainter extends CustomPainter {
  const _DurationDialPainter({required this.progress});

  final double progress;

  static const double _startAngle = math.pi * 0.75;
  static const double _sweepAngle = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 20;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final trackPaint = Paint()
      ..color = AppTheme.borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final activePaint = Paint()
      ..color = AppTheme.primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(bounds, _startAngle, _sweepAngle, false, trackPaint);
    if (progress > 0) {
      canvas.drawArc(
        bounds,
        _startAngle,
        _sweepAngle * progress,
        false,
        activePaint,
      );
    }

    final thumbAngle = _startAngle + _sweepAngle * progress;
    final thumbCenter = Offset(
      center.dx + radius * math.cos(thumbAngle),
      center.dy + radius * math.sin(thumbAngle),
    );
    canvas.drawLine(
      center,
      thumbCenter,
      Paint()
        ..color = AppTheme.primaryDark.withValues(alpha: 0.75)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    final knobBounds = Rect.fromCircle(center: center, radius: 34);
    canvas.drawShadow(
      Path()..addOval(knobBounds),
      Colors.black.withValues(alpha: 0.2),
      5,
      true,
    );
    canvas.drawCircle(
      center,
      34,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFE8EEF3)],
        ).createShader(knobBounds),
    );
    canvas.drawCircle(
      center,
      34,
      Paint()
        ..color = AppTheme.borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(thumbAngle);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-2.5, -25, 5, 18),
        const Radius.circular(3),
      ),
      Paint()..color = AppTheme.primaryColor,
    );
    canvas.restore();
    canvas.drawCircle(center, 4, Paint()..color = AppTheme.primaryDark);
    canvas.drawCircle(thumbCenter, 10, Paint()..color = Colors.white);
    canvas.drawCircle(thumbCenter, 7, Paint()..color = AppTheme.accentColor);

    for (var tick = 0; tick <= 48; tick++) {
      final major = tick % 4 == 0;
      final angle = _startAngle + _sweepAngle * tick / 48;
      final inner = Offset(
        center.dx + (radius + 7) * math.cos(angle),
        center.dy + (radius + 7) * math.sin(angle),
      );
      final outer = Offset(
        center.dx + (radius + (major ? 13 : 10)) * math.cos(angle),
        center.dy + (radius + (major ? 13 : 10)) * math.sin(angle),
      );
      canvas.drawLine(
        inner,
        outer,
        Paint()
          ..color = AppTheme.primarySoft.withValues(alpha: major ? 0.7 : 0.35)
          ..strokeWidth = major ? 1.6 : 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DurationDialPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
