import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:parking_user_app/core/app_theme.dart';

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
    final boundedMinutes = minutes.clamp(minMinutes, maxMinutes).toInt();
    final progress = maxMinutes <= minMinutes
        ? 0.0
        : (boundedMinutes - minMinutes) / (maxMinutes - minMinutes);
    return Semantics(
      label: 'Parking duration',
      value: _formatDuration(boundedMinutes),
      increasedValue: _formatDuration(
        (boundedMinutes + 5).clamp(minMinutes, maxMinutes).toInt(),
      ),
      decreasedValue: _formatDuration(
        (boundedMinutes - 5).clamp(minMinutes, maxMinutes).toInt(),
      ),
      slider: true,
      onIncrease: () =>
          onChanged((boundedMinutes + 5).clamp(minMinutes, maxMinutes).toInt()),
      onDecrease: () =>
          onChanged((boundedMinutes - 5).clamp(minMinutes, maxMinutes).toInt()),
      child: Center(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (details) => _updateFromPosition(
            context,
            details.localPosition,
            boundedMinutes,
          ),
          onPanUpdate: (details) => _updateFromPosition(
            context,
            details.localPosition,
            boundedMinutes,
          ),
          onTapUp: (details) {
            final center = const Offset(112, 112);
            if ((details.localPosition - center).distance >= 48) {
              _updateFromPosition(
                context,
                details.localPosition,
                boundedMinutes,
              );
            }
          },
          child: SizedBox(
            width: 224,
            height: 224,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size.square(224),
                  painter: _DurationDialPainter(progress: progress),
                ),
                Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  elevation: 3,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _editDuration(context, boundedMinutes),
                    child: SizedBox(
                      width: 126,
                      height: 126,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'PARKING TIME',
                            style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            _formatDuration(boundedMinutes),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppTheme.primaryDark,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'TAP TO EDIT',
                            style: TextStyle(
                              color: AppTheme.primaryColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _updateFromPosition(
    BuildContext context,
    Offset position,
    int currentMinutes,
  ) {
    const center = Offset(112, 112);
    final offset = position - center;
    if (offset.distance < 72) return;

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

  String _formatDuration(int value) {
    final hours = value ~/ 60;
    final remainder = value % 60;
    if (hours == 0) return '${remainder}m';
    if (remainder == 0) return '${hours}h';
    return '${hours}h ${remainder}m';
  }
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
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Set parking time'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: 'Minutes',
        helperText:
            'Choose between ${widget.minMinutes} and ${widget.maxMinutes} minutes',
        errorText: _errorText,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          final value = int.tryParse(_controller.text);
          if (value == null ||
              value < widget.minMinutes ||
              value > widget.maxMinutes) {
            setState(
              () => _errorText =
                  'Enter a value from ${widget.minMinutes} to ${widget.maxMinutes}.',
            );
            return;
          }
          Navigator.of(context).pop(value);
        },
        child: const Text('Apply'),
      ),
    ],
  );
}

class _DurationDialPainter extends CustomPainter {
  const _DurationDialPainter({required this.progress});

  final double progress;

  static const double _startAngle = math.pi * 0.75;
  static const double _sweepAngle = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 16;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final trackPaint = Paint()
      ..color = AppTheme.borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;
    final activePaint = Paint()
      ..color = AppTheme.primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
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
    canvas.drawCircle(thumbCenter, 10, Paint()..color = AppTheme.accentColor);
    canvas.drawCircle(thumbCenter, 4, Paint()..color = Colors.white);

    final tickPaint = Paint()
      ..color = AppTheme.primarySoft.withValues(alpha: 0.55)
      ..strokeWidth = 2;
    for (var tick = 0; tick <= 12; tick++) {
      final angle = _startAngle + _sweepAngle * tick / 12;
      final inner = Offset(
        center.dx + (radius + 14) * math.cos(angle),
        center.dy + (radius + 14) * math.sin(angle),
      );
      final outer = Offset(
        center.dx + (radius + 18) * math.cos(angle),
        center.dy + (radius + 18) * math.sin(angle),
      );
      canvas.drawLine(inner, outer, tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DurationDialPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
