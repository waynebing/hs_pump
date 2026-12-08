/// 基础率图表分页：每页最多 [maxPerPage] 段，各页段数尽量均分。
abstract final class UtouchBasalChartPager {
  static const int maxPerPage = 6;

  static bool usesPager(int segmentCount) => segmentCount > maxPerPage;

  static List<int> pageSizes(int segmentCount) {
    if (segmentCount <= 0) {
      return const [];
    }
    if (segmentCount <= maxPerPage) {
      return [segmentCount];
    }
    final pageCount = (segmentCount + maxPerPage - 1) ~/ maxPerPage;
    final base = segmentCount ~/ pageCount;
    final remainder = segmentCount % pageCount;
    return List.generate(
      pageCount,
      (index) => base + (index < remainder ? 1 : 0),
    );
  }

  static int pageCount(int segmentCount) => pageSizes(segmentCount).length;

  static int pageStart(int segmentCount, int pageIndex) {
    final sizes = pageSizes(segmentCount);
    if (pageIndex <= 0) {
      return 0;
    }
    var start = 0;
    for (var i = 0; i < pageIndex && i < sizes.length; i++) {
      start += sizes[i];
    }
    return start;
  }

  static int pageEnd(int segmentCount, int pageIndex) {
    final sizes = pageSizes(segmentCount);
    if (sizes.isEmpty || pageIndex < 0) {
      return 0;
    }
    final safeIndex = pageIndex.clamp(0, sizes.length - 1);
    return pageStart(segmentCount, safeIndex) + sizes[safeIndex];
  }

  static int pageIndexForSegment(int segmentCount, int segmentIndex) {
    if (segmentCount <= 0 || segmentIndex <= 0) {
      return 0;
    }
    var start = 0;
    final sizes = pageSizes(segmentCount);
    for (var page = 0; page < sizes.length; page++) {
      final end = start + sizes[page];
      if (segmentIndex < end) {
        return page;
      }
      start = end;
    }
    return (sizes.length - 1).clamp(0, sizes.length);
  }
}
