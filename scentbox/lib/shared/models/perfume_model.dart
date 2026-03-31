import 'accord_model.dart';
import 'brand_model.dart';
import 'note_model.dart';

enum PerfumeGender { men, women, unisex }

extension PerfumeGenderExt on PerfumeGender {
  String get label => switch (this) {
        PerfumeGender.men => 'Men',
        PerfumeGender.women => 'Women',
        PerfumeGender.unisex => 'Unisex',
      };

  static PerfumeGender? fromString(String? value) => switch (value) {
        'men' => PerfumeGender.men,
        'women' => PerfumeGender.women,
        'unisex' => PerfumeGender.unisex,
        _ => null,
      };
}

class PerfumeModel {
  final String id;
  final String name;
  final String slug;
  final String brandId;
  final BrandModel? brand;

  final PerfumeGender? gender;
  final int? releaseYear;
  final String? concentration; // EDP, EDT, Parfum, EDC
  final String? description;
  final String? perfumer;

  final String? imageUrl;
  final String? thumbnailUrl;

  // Denormalized stats
  final double avgRating;
  final int ratingCount;
  final int reviewCount;
  final int logCount;
  final int wishlistCount;

  // Only populated on detail screen
  final List<PerfumeNoteModel>? notes;
  final List<PerfumeAccordModel>? accords;

  const PerfumeModel({
    required this.id,
    required this.name,
    required this.slug,
    required this.brandId,
    this.brand,
    this.gender,
    this.releaseYear,
    this.concentration,
    this.description,
    this.perfumer,
    this.imageUrl,
    this.thumbnailUrl,
    this.avgRating = 0,
    this.ratingCount = 0,
    this.reviewCount = 0,
    this.logCount = 0,
    this.wishlistCount = 0,
    this.notes,
    this.accords,
  });

  factory PerfumeModel.fromJson(Map<String, dynamic> json) => PerfumeModel(
        id: json['id'] as String,
        name: json['name'] as String,
        slug: json['slug'] as String,
        brandId: json['brand_id'] as String,
        brand: json['brands'] != null
            ? BrandModel.fromJson(json['brands'] as Map<String, dynamic>)
            : null,
        gender: PerfumeGenderExt.fromString(json['gender'] as String?),
        releaseYear: json['release_year'] as int?,
        concentration: json['concentration'] as String?,
        description: json['description'] as String?,
        perfumer: json['perfumer'] as String?,
        imageUrl: json['image_url'] as String?,
        thumbnailUrl: json['thumbnail_url'] as String?,
        avgRating: (json['avg_rating'] as num?)?.toDouble() ?? 0.0,
        ratingCount: (json['rating_count'] as int?) ?? 0,
        reviewCount: (json['review_count'] as int?) ?? 0,
        logCount: (json['log_count'] as int?) ?? 0,
        wishlistCount: (json['wishlist_count'] as int?) ?? 0,
        notes: (json['perfume_notes'] as List<dynamic>?)
            ?.map((e) => PerfumeNoteModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        accords: (json['perfume_accords'] as List<dynamic>?)
            ?.map((e) => PerfumeAccordModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  String get brandName => brand?.name ?? '';
}
