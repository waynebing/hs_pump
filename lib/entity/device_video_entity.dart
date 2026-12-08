class DeviceVideoEntity {
  String? id;
  String? title;
  String? url;
  String? summary;
  double? durationSeconds;
  int? sectionNo;
  String? coverUrl;

  DeviceVideoEntity({
    this.id,
    this.title,
    this.url,
    this.summary,
    this.durationSeconds,
    this.sectionNo,
    this.coverUrl,
  });

  factory DeviceVideoEntity.fromJson(Map<String, dynamic> json) {
    double? duration;
    final dynamic rawDuration = json['durationSeconds'];
    if (rawDuration is num) {
      duration = rawDuration.toDouble();
    } else if (rawDuration != null) {
      duration = double.tryParse(rawDuration.toString());
    }

    int? section;
    final dynamic rawSection = json['sectionNo'];
    if (rawSection is int) {
      section = rawSection;
    } else if (rawSection != null) {
      section = int.tryParse(rawSection.toString());
    }

    final String? cover = json['coverUrl']?.toString().trim();
    return DeviceVideoEntity(
      id: json['id']?.toString(),
      title: json['title']?.toString(),
      url: json['url']?.toString(),
      summary: json['summary']?.toString(),
      durationSeconds: duration,
      sectionNo: section,
      coverUrl: cover != null && cover.isNotEmpty ? cover : null,
    );
  }

  static List<DeviceVideoEntity> listFromJson(dynamic raw) {
    if (raw is! List) return const <DeviceVideoEntity>[];
    final List<DeviceVideoEntity> result = <DeviceVideoEntity>[];
    for (final dynamic item in raw) {
      if (item is! Map) continue;
      final DeviceVideoEntity entity =
          DeviceVideoEntity.fromJson(Map<String, dynamic>.from(item));
      if ((entity.url ?? '').trim().isNotEmpty) {
        result.add(entity);
      }
    }
    return result;
  }

  bool get hasCover => (coverUrl ?? '').trim().isNotEmpty;

  String get formattedDuration {
    final double secs = durationSeconds ?? 0;
    if (secs <= 0) return '';
    final int total = secs.round();
    final int minutes = total ~/ 60;
    final int seconds = total % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}
