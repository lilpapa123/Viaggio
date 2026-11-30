import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The design's famous place for each country named on the world map, with
/// that country's name label, from `assets/maps/landmarks.json`. Everything
/// is in the map's 1308.2×874 space; the art is 120×90.
class Landmark {
  Landmark._(Map<String, dynamic> json, this.art)
    : country = json['country'] as String,
      name = json['landmark'] as String,
      label = Offset(
        (json['labelX'] as num).toDouble(),
        (json['labelY'] as num).toDouble(),
      ),
      labelSize = (json['labelSize'] as num).toDouble(),
      icon = Rect.fromLTWH(
        (json['iconLeft'] as num).toDouble(),
        (json['iconTop'] as num).toDouble(),
        120 * (json['iconScale'] as num).toDouble(),
        90 * (json['iconScale'] as num).toDouble(),
      );

  final String country;

  /// The landmark, e.g. "Pyramids of Giza".
  final String name;

  /// The middle of the country's name, and its font size in map units.
  final Offset label;
  final double labelSize;

  /// Where the art goes on the map, standing just above the name.
  final Rect icon;

  /// The flat art in its 120×90 box, its edges already faded out.
  final Picture art;
}

/// Fades the art's edges out in an oval, as the design's map does.
Picture _faded(Picture flat) {
  final recorder = PictureRecorder();
  final box = const Rect.fromLTWH(0, 0, 120, 90);
  final canvas = Canvas(recorder, box)..saveLayer(box, Paint());
  canvas.drawPicture(flat);
  canvas.drawRect(
    box,
    Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = Gradient.radial(
        const Offset(60, 50),
        62,
        const [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
        const [.7, 1],
        TileMode.clamp,
        // Squashed to 80% of its height around y = 50.
        (Matrix4.identity()
              ..setEntry(1, 1, .8)
              ..setEntry(1, 3, 10))
            .storage,
      ),
  );
  canvas.restore();
  return recorder.endRecording();
}

final landmarksProvider = FutureProvider<List<Landmark>>((ref) async {
  final rows = jsonDecode(
    await rootBundle.loadString('assets/maps/landmarks.json'),
  ) as List;
  return Future.wait([
    for (final row in rows.cast<Map<String, dynamic>>())
      vg
          .loadPicture(
            SvgAssetLoader('assets/landmarks/${row['asset']}.svg'),
            null,
          )
          .then((info) => Landmark._(row, _faded(info.picture))),
  ]);
});
