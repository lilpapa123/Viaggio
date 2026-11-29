import 'package:favorite_places/models/place.dart';
import 'package:favorite_places/screens/places_detail.dart';
import 'package:favorite_places/theme/app_theme.dart';
import 'package:favorite_places/widgets/place_photo.dart';
import 'package:flutter/material.dart';

/// The user's own places as 3 staggered columns of photos (Account tab),
/// each photo whole in its own shape. A tile opens the place; a stack icon
/// marks places with several photos.
class PlacesGrid extends StatelessWidget {
  const PlacesGrid({super.key, required this.places});

  final List<Place> places;

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var column = 0; column < 3; column++) ...[
          if (column > 0) const SizedBox(width: _gap),
          Expanded(
            child: Column(
              children: [
                // Across then down, so the newest places stay on top.
                for (var i = column; i < places.length; i += 3) ...[
                  if (i >= 3) const SizedBox(height: _gap),
                  _Tile(place: places[i]),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.place});

  final Place place;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: place.title,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (ctx) => PlacesDetailScreen(placeId: place.id),
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A15171C),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              children: [
                PlacePhoto(
                  photo: place.photos.firstOrNull,
                  tint: AppColors.tintFor(place.id),
                  iconSize: 22,
                  ownShape: true,
                ),
                if (place.photos.length > 1)
                  const Positioned(
                    right: 6,
                    top: 6,
                    child: Icon(
                      Icons.collections_rounded,
                      size: 16,
                      color: Colors.white,
                      shadows: [
                        Shadow(color: Color(0x66000000), blurRadius: 3),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
