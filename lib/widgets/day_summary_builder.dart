import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../data/stats/daily_summary.dart';

class DaySummaryBuilder extends StatefulWidget {
  const DaySummaryBuilder({
    super.key,
    required this.day,
    required this.builder,
  });
  final DateTime? day;
  final Widget Function(BuildContext, DailySummary) builder;
  @override
  State<DaySummaryBuilder> createState() => _DaySummaryBuilderState();
}

class _DaySummaryBuilderState extends State<DaySummaryBuilder> {
  AppState? _state;
  DateTime? _day;
  Stream<List<FoodLogEntry>>? _stream;
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final day = widget.day;
    if (day == null) return widget.builder(context, state.todaySummary);
    if (_day != day || _state != state) {
      _day = day;
      _state = state;
      _stream = state.watchEntriesForDate(day);
    }
    return StreamBuilder<List<FoodLogEntry>>(
      key: ObjectKey(_stream),
      stream: _stream,
      builder: (context, snapshot) => widget.builder(
        context,
        DailySummary.fromEntries(snapshot.data ?? const []),
      ),
    );
  }
}
