import 'perfume_model.dart';
import 'profile_model.dart';

enum LogStatus { owned, tried, sampled, wishlist }

extension LogStatusExt on LogStatus {
  String get value => switch (this) {
        LogStatus.owned => 'owned',
        LogStatus.tried => 'tried',
        LogStatus.sampled => 'sampled',
        LogStatus.wishlist => 'wishlist',
      };

  String get label => switch (this) {
        LogStatus.owned => 'Koleksiyonumda',
        LogStatus.tried => 'Denedim',
        LogStatus.sampled => 'Sample/Decant',
        LogStatus.wishlist => 'İstek Listem',
      };

  String get emoji => switch (this) {
        LogStatus.owned => '🧴',
        LogStatus.tried => '👃',
        LogStatus.sampled => '💧',
        LogStatus.wishlist => '💝',
      };

  static LogStatus fromString(String value) => switch (value) {
        'owned' => LogStatus.owned,
        'tried' => LogStatus.tried,
        'sampled' => LogStatus.sampled,
        'wishlist' => LogStatus.wishlist,
        _ => LogStatus.tried,
      };
}

// ─── Season ──────────────────────────────────────────────────────────────────

enum LogSeason { spring, summer, fall, winter }

extension LogSeasonExt on LogSeason {
  String get value => switch (this) {
        LogSeason.spring => 'spring',
        LogSeason.summer => 'summer',
        LogSeason.fall => 'fall',
        LogSeason.winter => 'winter',
      };

  String get label => switch (this) {
        LogSeason.spring => 'İlkbahar',
        LogSeason.summer => 'Yaz',
        LogSeason.fall => 'Sonbahar',
        LogSeason.winter => 'Kış',
      };

  String get emoji => switch (this) {
        LogSeason.spring => '🌸',
        LogSeason.summer => '☀️',
        LogSeason.fall => '🍂',
        LogSeason.winter => '❄️',
      };

  static LogSeason? fromString(String v) => switch (v) {
        'spring' => LogSeason.spring,
        'summer' => LogSeason.summer,
        'fall' => LogSeason.fall,
        'winter' => LogSeason.winter,
        _ => null,
      };
}

// ─── Gender Impression ───────────────────────────────────────────────────────

enum GenderImpression { feminine, unisex, masculine }

extension GenderImpressionExt on GenderImpression {
  String get value => switch (this) {
        GenderImpression.feminine => 'feminine',
        GenderImpression.unisex => 'unisex',
        GenderImpression.masculine => 'masculine',
      };

  String get label => switch (this) {
        GenderImpression.feminine => 'Feminen',
        GenderImpression.unisex => 'Unisex',
        GenderImpression.masculine => 'Maskülen',
      };

  static GenderImpression? fromString(String? v) => switch (v) {
        'feminine' => GenderImpression.feminine,
        'unisex' => GenderImpression.unisex,
        'masculine' => GenderImpression.masculine,
        _ => null,
      };
}

// ─── LogModel ────────────────────────────────────────────────────────────────

class LogModel {
  final String id;
  final String userId;
  final String perfumeId;
  final double? rating;
  final String? reviewText;
  final LogStatus status;
  final DateTime loggedDate;
  final bool isFavorite;
  final DateTime createdAt;

  // Fragrantica-style extra ratings (all optional, 1-5)
  final int? longevity;
  final int? sillage;
  final int? valueForMoney;
  final List<LogSeason> season;
  final GenderImpression? genderImpression;

  // Joined data (optional, for feed display)
  final PerfumeModel? perfume;
  final ProfileModel? profile;

  const LogModel({
    required this.id,
    required this.userId,
    required this.perfumeId,
    this.rating,
    this.reviewText,
    required this.status,
    required this.loggedDate,
    this.isFavorite = false,
    required this.createdAt,
    this.longevity,
    this.sillage,
    this.valueForMoney,
    this.season = const [],
    this.genderImpression,
    this.perfume,
    this.profile,
  });

  factory LogModel.fromJson(Map<String, dynamic> json) => LogModel(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        perfumeId: json['perfume_id'] as String,
        rating: (json['rating'] as num?)?.toDouble(),
        reviewText: json['review_text'] as String?,
        status: LogStatusExt.fromString(json['status'] as String),
        loggedDate: DateTime.parse(json['logged_date'] as String),
        isFavorite: (json['is_favorite'] as bool?) ?? false,
        createdAt: DateTime.parse(json['created_at'] as String),
        longevity: json['longevity'] as int?,
        sillage: json['sillage'] as int?,
        valueForMoney: json['value_for_money'] as int?,
        season: (json['season'] as List<dynamic>?)
                ?.map((s) => LogSeasonExt.fromString(s as String))
                .whereType<LogSeason>()
                .toList() ??
            [],
        genderImpression:
            GenderImpressionExt.fromString(json['gender_impression'] as String?),
        perfume: json['perfumes'] != null
            ? PerfumeModel.fromJson(json['perfumes'] as Map<String, dynamic>)
            : null,
        profile: json['profiles'] != null
            ? ProfileModel.fromJson(json['profiles'] as Map<String, dynamic>)
            : null,
      );
}
