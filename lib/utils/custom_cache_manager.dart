import 'package:flutter_cache_manager/flutter_cache_manager.dart';

class CustomCacheManager extends CacheManager
{
  static const key = 'customCache';

  static CustomCacheManager instance = CustomCacheManager();

  factory CustomCacheManager() {
    return CustomCacheManager._();
  }

  CustomCacheManager._() : super(Config(
    key,
    stalePeriod: Duration(hours: 1),
    maxNrOfCacheObjects: 1000,
    repo: JsonCacheInfoRepository(databaseName: key),
    fileService: HttpFileService(),
  ));
}