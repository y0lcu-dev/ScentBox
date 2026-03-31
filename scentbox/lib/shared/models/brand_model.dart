class BrandModel {
  final String id;
  final String name;
  final String slug;
  final String? country;
  final String? description;
  final String? logoUrl;
  final String? websiteUrl;
  final int? foundedYear;
  final int perfumeCount;

  const BrandModel({
    required this.id,
    required this.name,
    required this.slug,
    this.country,
    this.description,
    this.logoUrl,
    this.websiteUrl,
    this.foundedYear,
    this.perfumeCount = 0,
  });

  factory BrandModel.fromJson(Map<String, dynamic> json) => BrandModel(
        id: json['id'] as String,
        name: json['name'] as String,
        slug: json['slug'] as String,
        country: json['country'] as String?,
        description: json['description'] as String?,
        logoUrl: json['logo_url'] as String?,
        websiteUrl: json['website_url'] as String?,
        foundedYear: json['founded_year'] as int?,
        perfumeCount: (json['perfume_count'] as int?) ?? 0,
      );
}
