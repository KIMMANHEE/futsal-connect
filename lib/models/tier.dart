/// 동호회 실력 등급(티어) 척도.
///
/// 세부 11단계를 하나의 정수(1~11)로 다룬다. 정렬·평균 계산에 유리하다.
/// - 비기너 1~3        → level 1,2,3
/// - 아마추어 1~5      → level 4,5,6,7,8
/// - 세미프로 1~2      → level 9,10
/// - 프로              → level 11
class Tier {
  const Tier._();

  static const int min = 1;
  static const int max = 11;

  /// 선택 가능한 모든 등급 레벨(오름차순).
  static const List<int> levels = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];

  static const Map<int, String> _labels = {
    1: '비기너 1',
    2: '비기너 2',
    3: '비기너 3',
    4: '아마추어 1',
    5: '아마추어 2',
    6: '아마추어 3',
    7: '아마추어 4',
    8: '아마추어 5',
    9: '세미프로 1',
    10: '세미프로 2',
    11: '프로',
  };

  /// level(1~11) → "아마추어 3" 형태 라벨. 범위를 벗어나면 보정한다.
  static String label(int level) => _labels[_clamp(level)] ?? '미평가';

  /// level → 대분류("비기너"/"아마추어"/"세미프로"/"프로").
  static String category(int level) {
    final l = _clamp(level);
    if (l <= 3) return '비기너';
    if (l <= 8) return '아마추어';
    if (l <= 10) return '세미프로';
    return '프로';
  }

  /// 평균값(double) → 반올림한 대표 라벨. 데이터가 없으면 null.
  static String? labelForAverage(double? avg) =>
      avg == null ? null : label(avg.round());

  static int _clamp(int level) =>
      level < min ? min : (level > max ? max : level);
}
