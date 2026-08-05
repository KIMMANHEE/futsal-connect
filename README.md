# Futsal Connect ⚽

풋살 동호회 관리 애플리케이션 (Flutter).

기획서: [`docs/개발기획서.md`](docs/개발기획서.md) · 원본 기획/UI 자료: `어플리케이션 UI 디자인 요청-handoff/`

## 현재 상태 (1단계)

Firebase 없이 **목업 데이터**로 동작하는 10개 화면 + 디자인 시스템.
스플래시 → 로그인 → 프로필설정 → (하단 6탭) 대시보드/투표/팀구성/스코어링/채팅/프로필,
가위바위보 화면, 다크모드 토글, 경기 타이머.

## 실행 방법 (로컬 PC)

이 저장소에는 `lib/`, `pubspec.yaml`, `test/`만 포함되어 있고,
Android/iOS/web 등 **플랫폼 폴더는 포함되어 있지 않습니다**. 처음 한 번만 생성해 주세요.

```bash
# 1) Flutter 설치 확인
flutter --version
flutter doctor

# 2) 플랫폼 폴더 생성 (기존 lib/ 는 유지됨)
flutter create --platforms=android,ios,web .

# 3) 의존성 설치
flutter pub get

# 4) 실행 (연결된 기기/에뮬레이터 또는 크롬)
flutter run
# 또는 웹으로 빠르게 확인:
flutter run -d chrome
```

## 검증

```bash
flutter analyze      # 정적 분석
flutter test         # 위젯/유닛 테스트
```

## 폴더 구조

```
lib/
  main.dart, app.dart
  core/theme/     색상·타이포·테마·다크모드 토글
  core/router/    go_router + 하단 6탭 Shell
  core/widgets/   공통 재사용 위젯
  models/         목업 모델
  data/mock/      목업 데이터 + Riverpod provider
  features/       화면 (auth/dashboard/team/vote/scoring/chat/profile)
```

## 다음 단계

`docs/개발기획서.md` §7 로드맵 참고. 2단계부터 Firebase(Auth·Firestore·Storage·FCM) 연동.
