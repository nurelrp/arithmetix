// Sounds are synthesised into small WAV files in memory (no sound files in the app). Synth from Numo.
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';

enum Wave { triangle, square, sine, saw }

class Note {
  final double freq, dur, vol, at;
  final Wave wave;
  final bool pad; // a soft swell instead of a pluck
  const Note(this.freq, {this.dur = .09, this.wave = Wave.triangle, this.vol = .14, this.at = 0, this.pad = false});
}

const _rate = 22050;

Uint8List _wav(List<Note> notes, {double? length}) {
  final end = length ?? notes.map((n) => n.at + n.dur + .02).reduce(math.max);
  final len = (end * _rate).ceil();
  final mix = Float64List(len);
  for (final n in notes) {
    final start = (n.at * _rate).floor(), count = (n.dur * _rate).floor();
    for (var i = 0; i < count && (length != null || start + i < len); i++) {
      final t = i / _rate, ph = (t * n.freq) % 1;
      final s = switch (n.wave) {
        Wave.sine => math.sin(2 * math.pi * ph),
        Wave.square => ph < .5 ? 1.0 : -1.0,
        Wave.saw => 2 * ph - 1,
        Wave.triangle => 4 * (ph < .5 ? ph : 1 - ph) - 1,
      };
      final x = i / count;
      final env = n.pad
          ? n.vol * math.sin(math.pi * x) // fades in and out, so the loop has no clicks
          : n.vol * math.pow(.001 / n.vol, x); // exponential fade like the web synth
      mix[(start + i) % len] += s * env;
    }
  }
  final data = ByteData(44 + len * 2);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + len * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, _rate, Endian.little)
    ..setUint32(28, _rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, len * 2, Endian.little);
  for (var i = 0; i < len; i++) {
    data.setInt16(44 + i * 2, (mix[i].clamp(-1.0, 1.0) * 32000).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

double _st(double base, num semis) => base * math.pow(2, semis / 12);

class Sfx {
  bool on = true;
  final _cache = <String, Uint8List>{};
  final _players = List.generate(3, (_) => AudioPlayer());
  var _next = 0;

  void _play(String key, List<Note> Function() notes) {
    if (!on) return;
    try {
      final bytes = _cache.putIfAbsent(key, () => _wav(notes()));
      final p = _players[_next++ % _players.length];
      p.stop().then((_) => p.play(BytesSource(bytes, mimeType: 'audio/wav'))).catchError((_) {});
    } catch (_) {/* no audio on this device */}
  }

  void right() => _play('right', () => [for (var i = 0; i < 3; i++) Note(_st(659, const [0, 4, 7][i]), dur: .16, wave: Wave.sine, vol: .13, at: i * .07)]);
  void wrong() => _play('wrong', () => const [Note(220, dur: .16, wave: Wave.square, vol: .06), Note(165, dur: .24, wave: Wave.square, vol: .05, at: .1)]);
  void bead() => _play('bead', () => const [Note(1400, dur: .035, wave: Wave.triangle, vol: .08), Note(700, dur: .04, wave: Wave.sine, vol: .06, at: .01)]);
  void flash() => _play('flash', () => const [Note(988, dur: .06, wave: Wave.sine, vol: .07)]);
  void tap() => _play('tap', () => const [Note(520, dur: .04, wave: Wave.triangle, vol: .06)]);
  void win() => _play('win', () => [for (var i = 0; i < 5; i++) Note(_st(523, const [0, 4, 7, 12, 16][i]), dur: .26, vol: .14, at: i * .1)]);
  void lose() => _play('lose', () => [for (var i = 0; i < 4; i++) Note(_st(330, const [7, 4, 0, -5][i]), dur: .25, wave: Wave.sine, vol: .12, at: i * .14)]);
  void streak() => _play('streak', () => [for (var i = 0; i < 4; i++) Note(_st(784, const [0, 7, 12, 19][i]), dur: .14, wave: Wave.sine, vol: .1, at: i * .06)]);
}

final sfx = Sfx();
