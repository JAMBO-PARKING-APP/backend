import 'package:flutter/material.dart';
import 'package:parking_user_app/core/widgets/duration_knob.dart';

class SmartRadialDurationPicker extends StatelessWidget {
  const SmartRadialDurationPicker({
    super.key,
    required this.minutes,
    required this.maxMinutes,
    required this.onChanged,
  });

  final int minutes;
  final int maxMinutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => DurationKnob(
    minutes: minutes,
    minMinutes: 15,
    maxMinutes: maxMinutes < 15 ? 15 : maxMinutes,
    onChanged: onChanged,
  );
}
