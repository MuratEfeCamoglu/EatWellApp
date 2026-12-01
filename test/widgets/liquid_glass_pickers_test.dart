import 'package:denge/theme/app_theme.dart';
import 'package:denge/widgets/liquid_glass_date_picker.dart';
import 'package:denge/widgets/liquid_glass_dialog.dart';
import 'package:denge/widgets/liquid_glass_time_picker.dart';
import 'package:denge/widgets/measurement_ruler_picker.dart';
import 'package:denge/widgets/weight_input_dialog.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> host(
    WidgetTester tester,
    VoidCallback Function(BuildContext) action, {
    bool dark = false,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: dark
            ? AppTheme.dark(reduceMotion: true)
            : AppTheme.light(reduceMotion: true),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: action(context),
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();
  }

  testWidgets('calendar returns selected date and stays within its range', (
    tester,
  ) async {
    DateTime? selected;
    await host(
      tester,
      (context) => () async {
        selected = await showLiquidGlassDatePicker(
          context: context,
          initialDate: DateTime(2026, 5, 12),
          firstDate: DateTime(2026, 5),
          lastDate: DateTime(2026, 5, 31),
        );
      },
    );
    final calendar = tester.widget<CalendarDatePicker>(
      find.byType(CalendarDatePicker),
    );
    expect(calendar.firstDate, DateTime(2026, 5));
    expect(calendar.lastDate, DateTime(2026, 5, 31));
    expect(find.textContaining('Mayıs'), findsOneWidget);
    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seç'));
    await tester.pumpAndSettle();
    expect(selected, DateTime(2026, 5, 20));
  });

  testWidgets('time wheels return exact hour and minute on confirmation', (
    tester,
  ) async {
    TimeOfDay? selected;
    await host(
      tester,
      (context) => () async {
        selected = await showLiquidGlassTimePicker(
          context: context,
          initialTime: const TimeOfDay(hour: 8, minute: 30),
        );
      },
    );
    final wheels = tester
        .widgetList<CupertinoPicker>(find.byType(CupertinoPicker))
        .toList();
    wheels[0].scrollController!.jumpToItem(23);
    wheels[1].scrollController!.jumpToItem(59);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    expect(selected, const TimeOfDay(hour: 23, minute: 59));
  });

  testWidgets('closing the time picker discards its edited time', (
    tester,
  ) async {
    var time = const TimeOfDay(hour: 8, minute: 30);
    await host(
      tester,
      (context) => () async {
        final picked = await showLiquidGlassTimePicker(
          context: context,
          initialTime: time,
        );
        if (picked != null) time = picked;
      },
    );
    tester
        .widget<CupertinoPicker>(find.byType(CupertinoPicker).first)
        .scrollController!
        .jumpToItem(15);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Vazgeç'));
    await tester.pumpAndSettle();
    expect(time, const TimeOfDay(hour: 8, minute: 30));
  });

  testWidgets('opening the weight panel preserves decimal precision', (
    tester,
  ) async {
    double? selected;
    await host(
      tester,
      (context) => () async {
        selected = await showWeightInputDialog(
          context,
          title: 'Kilonu güncelle',
          initialKg: 75.25,
        );
      },
    );
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(selected, 75.25);
  });

  testWidgets('manual weight validation keeps invalid targets unsaved', (
    tester,
  ) async {
    double? selected;
    await host(
      tester,
      (context) => () async {
        selected = await showWeightInputDialog(
          context,
          title: 'Hedef kilon',
          initialKg: 65,
          validate: (kg) => kg >= 70 ? 'Hedefin 70 kg altında olmalı' : null,
        );
      },
    );
    await tester.tap(find.byTooltip('Kiloyu elle gir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'NaN');
    await tester.tap(find.text('Kaydet'));
    await tester.pump();
    expect(find.text('30–300 kg arasında bir değer gir.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '72,4');
    await tester.tap(find.text('Kaydet'));
    await tester.pump();
    expect(find.text('Hedefin 70 kg altında olmalı'), findsOneWidget);
    expect(selected, isNull);
    await tester.enterText(find.byType(TextField), '64,8');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(selected, 64.8);
  });

  testWidgets('ruler scroll respects bounds and reports exact decimal steps', (
    tester,
  ) async {
    var value = 30.4;
    final reported = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: StatefulBuilder(
                builder: (context, setState) => MeasurementRulerPicker(
                  value: value,
                  minimum: 30,
                  maximum: 31,
                  step: 0.1,
                  label: 'Kilo seçimi',
                  unit: 'kilogram',
                  onChanged: (next) => setState(() {
                    value = next;
                    reported.add(next);
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(reported, isEmpty);
    await tester.drag(
      find.byType(MeasurementRulerPicker),
      const Offset(-800, 0),
    );
    await tester.pumpAndSettle();
    expect(value, 31);
    await tester.drag(
      find.byType(MeasurementRulerPicker),
      const Offset(800, 0),
    );
    await tester.pumpAndSettle();
    expect(value, 30);
    expect(
      reported.every(
        (v) => v >= 30 && v <= 31 && v == double.parse(v.toStringAsFixed(1)),
      ),
      isTrue,
    );
  });

  testWidgets('long glass sheet remains scrollable at large text size', (
    tester,
  ) async {
    int? selected;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await host(
      tester,
      (context) => () async {
        selected = await showLiquidGlassBottomSheet<int>(
          context: context,
          builder: (context) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 30; i++)
                ListTile(
                  title: Text('Seçenek $i'),
                  onTap: () => Navigator.of(context).pop(i),
                ),
            ],
          ),
        );
      },
      dark: true,
      textScale: 2,
    );
    await tester.scrollUntilVisible(
      find.text('Seçenek 29'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Seçenek 29'));
    await tester.pumpAndSettle();
    expect(selected, 29);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('time picker fits narrow screen with large text, dark=$dark', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await host(
        tester,
        (context) =>
            () => showLiquidGlassTimePicker(
              context: context,
              initialTime: const TimeOfDay(hour: 9, minute: 15),
            ),
        dark: dark,
        textScale: 2,
      );
      await tester.ensureVisible(find.text('Tamam'));
      expect(tester.takeException(), isNull);
    });
  }
}
