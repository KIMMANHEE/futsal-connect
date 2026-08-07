# Futsal Connect ⚽

풋살 동호회 관리 애플리케이션 (Flutter + Firebase).

기획서: [`docs/개발기획서.md`](docs/개발기획서.md) · 원본 기획/UI 자료: `어플리케이션 UI 디자인 요청-handoff/`

## 구현 현황

Firebase(Auth · Firestore) 실연동 상태로 아래 기능이 동작합니다.

- **인증**: 이메일/비밀번호 로그인·회원가입·로그아웃, **Google 로그인**
- **프로필**: 이름·나이·주발·포지션·키·몸무게 Firestore 저장/조회
- **동호회**: 생성, 초대 코드 가입, 상세/멤버 관리, 나가기
- **투표**: 경기 투표 생성 + 참여/불참/미정 실시간 집계
- **채팅**: 동호회별 실시간 메시지
- **팀 구성**: 멤버 선택 → 3팀(파랑/노랑/빨강) 무작위 배정
- **경기/통계**: 12분 타이머 + 스코어 기록 저장, 동호회 누적 경기·팀별 전적
- **정산**: 참여비 정산 + 멤버별 납부 관리
- 다크모드, 하단 6탭 네비게이션

보안 규칙: [`firestore.rules`](firestore.rules) — 동호회 하위 데이터는 멤버만 접근.

## 실행 방법 (로컬 PC)

이 저장소에는 `lib/`, `pubspec.yaml`, `test/`, `assets/`만 포함되어 있고,
Android/iOS/web 플랫폼 폴더와 Firebase 설정파일은 로컬에서 생성/추가합니다.

```bash
# 1) 플랫폼 폴더 생성 (기존 lib/ 유지)
flutter create --platforms=android,ios,web .

# 2) Firebase 연결 (최초 1회) — lib/firebase_options.dart 생성
#    firebase-tools + flutterfire_cli 설치 후:
flutterfire configure

# 3) 의존성 설치 & 실행
flutter pub get
flutter run          # 또는  flutter run -d chrome
```

> `google-services.json` / `GoogleService-Info.plist` / `lib/firebase_options.dart`는
> `.gitignore` 처리되어 있어 각자 로컬에서 생성해야 합니다.

## 앱 아이콘 / 이름 (릴리스 준비)

**아이콘 생성** — 소스: `assets/icon/app_icon.png`(교체 가능):
```bash
flutter pub get
dart run flutter_launcher_icons
```
android/ios/web 아이콘이 한 번에 생성됩니다.

**앱 표시 이름 변경** ("futsal_connect" → "풋살 커넥트"):
- Android: `android/app/src/main/AndroidManifest.xml`의 `android:label` 값
- iOS: `ios/Runner/Info.plist`의 `CFBundleDisplayName`
- Web: `web/index.html`의 `<title>` 및 `web/manifest.json`의 `name`

## 검증

```bash
flutter analyze
flutter test
```

## 폴더 구조

```
lib/
  main.dart, app.dart
  core/theme/     색상·타이포·테마·다크모드
  core/router/    go_router + 하단 6탭 Shell + 인증 가드
  core/widgets/   공통 재사용 위젯
  models/         데이터 모델(Firestore + 목업 잔여)
  data/           Firestore 리포지토리 (user/club/vote/chat/match/settlement)
  features/       기능별 화면 (auth/dashboard/club/vote/team/scoring/chat/profile/settlement)
```
