import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/src/motion/lens_machine.dart';

const _bar = Size(360, 62);
const _cell = (360 - 16) / 4;

List<Rect> _marks() => [
  for (var i = 0; i < 4; i++)
    Rect.fromLTWH(8 + i * _cell - 4, 4, _cell + 8, 54),
];

LensMachine _machine([int selected = 0]) =>
    LensMachine(selected: selected)..layout(_bar, _marks());

void _run(LensMachine machine, double seconds) {
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    machine.advance(1 / 60);
  }
}

void main() {
  // Made by running the original in Node on the same moves of a finger. Each
  // frame is the bar, the lens, how much of a lens it is, how far it has grown
  // and the item it goes to.
  final recorded = jsonDecode(
    File('test/data/lens_motion.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  for (final MapEntry(key: name, value: data) in recorded.entries) {
    test('moves as the original does: $name', () {
      final events = (data['events'] as List).cast<List<dynamic>>();
      final frames = (data['frames'] as List).cast<List<dynamic>>();
      final machine = _machine();
      var next = 0;
      for (var i = 0; i < 130; i++) {
        for (final event in events.where((event) => event[0] == i)) {
          Offset at() => Offset(
            (event[2] as num).toDouble(),
            (event[3] as num).toDouble(),
          );
          switch (event[1]) {
            case 'press':
              machine.press(machine.hit(at().dx)!, at());
            case 'move':
              machine.move(at());
            default:
              machine.release(commit: event[1] == 'up');
          }
        }
        machine.advance(i % 7 == 3 ? 1 / 30 : 1 / 60);
        if (i % 5 != 0 && i >= 12) continue;
        final lens = machine.lens;
        final bar = machine.bar;
        final got = [
          bar.left,
          bar.top,
          bar.width,
          bar.height,
          lens.left,
          lens.top,
          lens.width,
          lens.height,
          machine.progress,
          machine.expansion,
          machine.selected.toDouble(),
        ];
        final want = frames[next++];
        for (var n = 0; n < got.length; n++) {
          expect(
            got[n],
            closeTo((want[n] as num).toDouble(), 0.001),
            reason: 'frame $i, number $n',
          );
        }
      }
      expect(next, frames.length);
    });
  }

  test('comes to rest exactly on the mark', () {
    final machine = _machine();
    machine.press(2, const Offset(220, 30));
    machine.advance(1 / 60);
    machine.release(commit: true);
    _run(machine, 4);
    expect(machine.isMoving, isFalse);
    expect(machine.bar, Offset.zero & _bar);
    expect(machine.lens, _marks()[2]);
    expect(machine.progress, 0);
  });

  test('a quick tap still shows the lens', () {
    final machine = _machine();
    machine.press(0, const Offset(50, 30));
    machine.advance(1 / 60);
    machine.release(commit: true);
    _run(machine, 0.2);
    expect(machine.progress, greaterThan(0.9));
  });

  test('goes back if the finger is taken away', () {
    final machine = _machine(1);
    machine.press(3, const Offset(310, 30));
    _run(machine, 0.3);
    machine.cancel();
    expect(machine.selected, 1);
    _run(machine, 4);
    expect(machine.lens, _marks()[1]);
  });

  test('flies to an item that was chosen without a finger', () {
    final machine = _machine();
    machine.select(3, raise: true);
    _run(machine, 0.2);
    expect(machine.progress, greaterThan(0.8));
    _run(machine, 4);
    expect(machine.lens, _marks()[3]);
    expect(machine.isMoving, isFalse);
  });
}
