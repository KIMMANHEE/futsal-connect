# Futsal Connect — iOS 대응 기획서

> **목적**: 지금까지 Android 기준으로 개발·검증한 **모든 기능이 iOS에서도 100% 동일하게
> 동작하도록** 만들기 위한 사전 점검·작업 계획서. 코드 구현에 앞서 "무엇을, 누가, 어떤
> 순서로" 해야 하는지 확정한다.
>
> - 작성일: 2026-08-11
> - 대상 플랫폼: iOS 13.0+ (현재 Xcode 프로젝트 배포 타깃과 일치), Android 병행 유지
> - 전제: `flutter create --platforms=ios .` 로 `ios/` 네이티브 프로젝트는 이미 생성·푸시됨.
>   딥링크 스킴/사진 권한 문구(Info.plist)는 PR #40에서 반영 완료.

---

## 0. 한눈에 보기 — iOS 릴리스까지 남은 관문

| # | 항목 | 심각도 | 담당 | 상태 |
|---|------|--------|------|------|
| 1 | Firebase iOS 앱 등록 + `GoogleService-Info.plist` | 🔴 필수 | 사용자(콘솔) → 내가 배치 | 미완 |
| 2 | `firebase_options.dart` 재생성(iOS 항목 포함) | 🔴 필수 | 사용자(`flutterfire configure`) | 미완 |
| 3 | **카메라 권한 문구**(`NSCameraUsageDescription`) — QR 스캔 | 🔴 필수(크래시) | 내가(코드) | **미완** |
| 4 | **Google 로그인 URL 스킴**(`CFBundleURLTypes` = REVERSED_CLIENT_ID) | 🔴 필수(로그인 불가) | 내가(코드) | **미완** |
| 5 | FCM APNs 키 + Xcode Push/Background 권한 | 🔴 필수(푸시) | 사용자(콘솔+Xcode) | 미완 |
| 6 | iOS 번들 ID 확정(`com.example.*` → 정식) | 🟠 중요 | 사용자 결정 → 내가 반영 | 미완 |
| 7 | `pod install`(Podfile 생성/의존성 설치) | 🟠 중요 | 사용자(Mac) | 미완 |
| 8 | 백그라운드 메시지 핸들러 등록 | 🟡 권장 | 내가(코드) | 미완 |
| 9 | iOS 실기기/시뮬레이터 기능 전수 QA | 🟠 중요 | 사용자(Mac) | 미완 |

> **컨테이너 한계**: 이 개발 환경에는 macOS/Xcode/CocoaPods가 없어 iOS **빌드·실행은
> 불가**합니다. 그래서 3·4·8번(코드/설정 파일)은 제가 작성·푸시하고, 1·2·5·7·9번(Mac
> 필요)은 사용자가 로컬에서 수행합니다. 각 단계는 사용자 "완료" 회신 후 다음으로 넘어갑니다.

---

## 1. 현재 코드베이스가 쓰는 플랫폼 의존 요소

`pubspec.yaml` 기준, iOS에서 별도 설정이 필요한 패키지와 그 이유:

| 패키지 | 기능 | iOS 추가 요구사항 |
|--------|------|-------------------|
| `firebase_core` | Firebase 초기화 | `GoogleService-Info.plist`, iOS 앱 등록, `firebase_options.dart` iOS 항목 |
| `firebase_auth` | 이메일/구글 로그인 | 위 + (구글) URL 스킴 |
| `cloud_firestore` | 데이터 저장/실시간 | 특이사항 없음(플러그인이 처리) |
| `firebase_messaging` | 푸시(FCM) | **APNs 키**, Push Notifications·Background Modes 권한, `registerForRemoteNotifications` |
| `firebase_storage` | 프로필/사진 업로드 | 특이사항 없음 |
| `flutter_local_notifications` | 포그라운드 배너 | `DarwinInitializationSettings` 권한 요청(현재 기본값), iOS 10+ 표시 옵션 |
| `google_sign_in` | 구글 로그인 | **`CFBundleURLTypes`에 REVERSED_CLIENT_ID** (없으면 콜백 복귀 실패) |
| `image_picker` | 프로필 사진 선택 | `NSPhotoLibraryUsageDescription` ✅(반영됨), 카메라 촬영도 쓰면 `NSCameraUsageDescription` |
| `mobile_scanner` | QR 스캔 가입 | **`NSCameraUsageDescription`** (없으면 카메라 접근 순간 크래시) |
| `qr_flutter` | QR 코드 생성 | 특이사항 없음(순수 렌더링) |
| `url_launcher` | 토스/카카오페이 딥링크 | `LSApplicationQueriesSchemes` ✅(반영됨) |
| `google_fonts` | 폰트 | 런타임 다운로드 → iOS도 동일 동작(오프라인 대비는 별건) |

---

## 2. 기능별 iOS 동작 점검 매트릭스

각 기능을 "iOS에서 그대로 동작하는지" 기준으로 분류.
**✅ 그대로 동작 / ⚠️ 설정 필요 / 🔴 설정 없으면 실패**.

| 기능 | 화면/모듈 | iOS 판정 | 필요 조치 |
|------|-----------|:---:|-----------|
| 스플래시·로그인·회원가입(이메일) | `features/auth` | ⚠️ | Firebase iOS 앱 등록(1·2번) |
| **구글 로그인** | `auth_providers.signInWithGoogle` | 🔴 | REVERSED_CLIENT_ID URL 스킴(4번) |
| 프로필 설정/수정 | `features/profile` | ✅ | — |
| **프로필 사진 업로드** | `profile_screen` + Storage | ⚠️ | 사진 권한 ✅ / 카메라 촬영 옵션 쓰면 카메라 권한 |
| 대시보드(다음 경기 배너 등) | `features/dashboard` | ✅ | — |
| 동호회 생성/목록/상세/회원관리 | `features/club` | ✅ | — |
| **QR 초대코드 생성** | `qr_flutter` | ✅ | — |
| **QR 스캔으로 가입** | `scan_join_screen`(mobile_scanner) | 🔴 | 카메라 권한(3번) |
| 출석 투표(실시간 집계) | `features/gameday` | ✅ | — |
| 팀 편성(가위바위보 드래프트) | `features/gameday/draft` | ✅ | — |
| 경기 진행·스코어·승점표 | `match_board_screen` | ✅ | — |
| 구장비 정산(요금 설정/공지) | `features/settlement` | ⚠️ | 푸시 알림(5번)에 의존하는 흐름 있음 |
| **토스/카카오페이 송금** | `payment_launcher` | ✅ | 스킴 조회 ✅(반영됨) — 앱 미설치 시 복사 폴백 |
| 채팅(실시간) | `features/chat` | ✅ | — |
| 공지사항 | `features/notice` | ✅ | — |
| **FCM 푸시(공지/투표/정산 알림)** | `fcm_service` + Functions | 🔴 | APNs·권한(5번) |
| 포그라운드 인앱 배너 | `fcm_service` local notif | ⚠️ | iOS 권한 요청(FCM 권한과 통합) |
| 다크모드/테마 | `core/theme` | ✅ | — |

> **결론**: 순수 Dart/Flutter·Firestore 로직(투표·팀편성·스코어·채팅·공지)은 iOS에서 **그대로
> 동작**한다. 위험 지점은 **네이티브 브리지가 걸린 4개 영역** — 구글 로그인, 카메라(QR),
> 푸시(FCM), 그리고 이 모두의 전제인 Firebase iOS 초기화 — 로 좁혀진다.

---

## 3. 확정된 결함 & 코드로 고칠 것 (내 담당)

컨테이너에서 파일 편집으로 처리 가능한 항목. 실제 검증은 사용자 iOS 빌드에서 확인.

### 3-1. 🔴 카메라 권한 문구 추가 (QR 스캔 크래시 방지)
`ios/Runner/Info.plist`에 추가:
```xml
<key>NSCameraUsageDescription</key>
<string>QR 코드로 동호회에 가입하기 위해 카메라 접근 권한이 필요합니다.</string>
```
> 근거: `mobile_scanner`는 `AVCaptureDevice`를 사용하며, iOS는 이 문구가 없으면 카메라
> 접근 순간 앱을 강제 종료한다.

### 3-2. 🔴 Google 로그인 URL 스킴 추가
`GoogleService-Info.plist`의 `REVERSED_CLIENT_ID` 값을 `CFBundleURLTypes`에 등록:
```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleTypeRole</key><string>Editor</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>com.googleusercontent.apps.XXXXXXXX-YYYYYYYY</string> <!-- REVERSED_CLIENT_ID -->
    </array>
  </dict>
</array>
```
> 실제 값은 Firebase iOS 앱 등록(1번) 후 발급되는 `GoogleService-Info.plist` 안에 있으므로,
> **1·2번이 끝난 뒤** 그 값으로 채워 넣는다. (그 전엔 자리표시자만 문서화)

### 3-3. 🟡 백그라운드 메시지 핸들러 등록(권장)
현재 `onBackgroundMessage` 미등록. 알림 표시는 notification-type라 시스템이 처리하지만,
데이터 처리 일관성을 위해 top-level 핸들러를 `main.dart`에 등록하는 것을 권장.
```dart
@pragma('vm:entry-point')
Future<void> _fcmBg(RemoteMessage m) async { /* no-op: 표시는 시스템이 담당 */ }
// main(): FirebaseMessaging.onBackgroundMessage(_fcmBg);
```

### 3-4. 🟡 iOS 포그라운드 알림 표시 옵션
iOS는 포그라운드에서 시스템 배너를 기본 억제한다. 현재는 `flutter_local_notifications`로
직접 배너를 띄우므로 동작하지만, FCM의 `setForegroundNotificationPresentationOptions`를
같이 켜 두면 이중 표시 없이 일관되게 만들 수 있다(선택).

---

## 4. Firebase iOS 설정 절차 (사용자 담당, Mac)

### 4-1. Firebase 콘솔에서 iOS 앱 추가
1. Firebase 콘솔 → 프로젝트 → **iOS 앱 추가**
2. **Apple 번들 ID** 입력 → 6번에서 확정할 정식 번들 ID 사용
   (예: `com.<도메인>.futsalconnect`)
3. `GoogleService-Info.plist` 다운로드
4. Xcode에서 **Runner 타깃에 파일 추가**(`ios/Runner/GoogleService-Info.plist`,
   "Copy items if needed" 체크). *단순 폴더 복사가 아니라 Xcode에 등록해야 번들에 포함됨.*
   - 이 파일은 `.gitignore`에 있어 저장소엔 커밋되지 않음(정상).

### 4-2. `firebase_options.dart` 재생성
```bash
dart pub global activate flutterfire_cli   # 최초 1회
flutterfire configure                       # iOS 앱 선택하여 재생성
```
> `lib/firebase_options.dart`도 gitignore 대상이라 로컬에만 존재. `main.dart`는 이미
> `DefaultFirebaseOptions.currentPlatform`을 쓰므로, iOS 항목만 채워지면 코드 수정 불필요.

### 4-3. CocoaPods 설치
```bash
cd ios && pod install && cd ..
# 최초 pod 미설치 시: sudo gem install cocoapods
```
> Firebase 파드는 iOS 13+ 필요. 생성되는 Podfile 상단에 `platform :ios, '13.0'` 확인.

---

## 5. FCM 푸시 iOS 활성화 (사용자 담당)

Android와 달리 iOS 푸시는 **APNs**를 거친다. 아래가 모두 있어야 실기기에서 알림 수신.

1. **APNs 인증 키(.p8) 발급** — Apple Developer → Keys → Apple Push Notifications service(APNs)
   활성화하여 `.p8` 생성(Key ID·Team ID 메모)
2. **Firebase 콘솔 업로드** — 프로젝트 설정 → Cloud Messaging → iOS 앱 → APNs 인증 키 업로드
3. **Xcode 권한(Capabilities)** — Runner 타깃 → Signing & Capabilities에서
   - **Push Notifications** 추가
   - **Background Modes** → *Remote notifications* 체크
4. **실기기 필요** — iOS 시뮬레이터는 원격 푸시 제한적. 실제 검증은 실기기 권장.
5. Apple Developer 유료 계정($99/년) 필요(푸시·배포 공통).

> 코드 측면: `fcm_service.dart`는 이미 권한 요청·토큰 저장·탭 라우팅을 구현. iOS에선
> `getToken()` 전에 APNs 토큰이 준비돼야 하는데, `firebase_messaging`이 스위즐링으로
> 자동 처리하므로 별도 Swift 코드는 원칙적으로 불필요(AppDelegate는 현재 기본 구성으로 충분).

---

## 6. 번들 ID / 서명 / 배포 준비 (사용자 결정 필요)

- 현재 Android `applicationId` = `com.example.futsal_connect` (**임시값**).
  iOS `PRODUCT_BUNDLE_IDENTIFIER`도 동일 계열 임시값 상태.
- **정식 번들 ID를 하나 확정**해야 함(예: `com.futsalconnect.app`). 이 값이
  Firebase iOS 앱 등록·APNs·앱스토어 커넥트에서 **모두 일치**해야 한다.
- 확정되면 제가 Android/iOS 양쪽 식별자와 문서를 맞춰 반영.
- 서명: Xcode에서 **Team 선택 + 자동 서명(Automatic signing)** 권장(개발 단계).

---

## 7. 역할 분담 요약

| 내가(코드/문서, 이 컨테이너에서) | 사용자(Mac/콘솔에서) |
|-----------------------------------|----------------------|
| `NSCameraUsageDescription` 추가(3-1) | Firebase iOS 앱 등록 + plist 배치(4-1) |
| Google URL 스킴 반영(3-2, 값 확보 후) | `flutterfire configure` 재생성(4-2) |
| 백그라운드 핸들러·포그라운드 옵션(3-3/3-4) | `pod install`(4-3) |
| 번들 ID 확정값 코드/문서 반영(6) | APNs 키·Xcode 권한(5) |
| 변경분 커밋/푸시/PR | 정식 번들 ID 결정(6) |
| — | iOS 실기기 QA 회신(9) |

---

## 8. 작업 순서(로드맵)

- **1단계 — 코드로 선반영(내 담당, 지금 바로 가능)**
  카메라 권한 문구(3-1), 백그라운드 핸들러(3-3), 포그라운드 옵션(3-4)은 값에 의존하지 않으니
  먼저 PR로 반영. Google URL 스킴(3-2)은 자리표시자와 주석으로 준비만.
- **2단계 — Firebase iOS 연결(사용자)**
  4-1 ~ 4-3 수행 → `GoogleService-Info.plist`의 `REVERSED_CLIENT_ID` 값을 내게 전달.
- **3단계 — Google 로그인 스킴 확정(내 담당)**
  전달받은 값으로 `CFBundleURLTypes` 채워 PR.
- **4단계 — 푸시 활성화(사용자)**
  5번(APNs·Xcode 권한) 수행.
- **5단계 — 번들 ID 확정 & 통일(공동)**
  6번 결정 → 코드 반영.
- **6단계 — iOS 전수 QA(사용자)**
  아래 9번 체크리스트로 실기기 확인 → 이슈 회신 → 수정 반복.

---

## 9. iOS 검증 체크리스트 (실기기 QA용)

빌드 후 아래를 순서대로 확인:

- [ ] 앱 실행/스플래시 → 로그인 화면 진입(Firebase 초기화 성공)
- [ ] 이메일 회원가입/로그인/로그아웃
- [ ] **구글 로그인**(계정 선택 후 앱으로 정상 복귀)
- [ ] 프로필 사진 선택(사진 권한 팝업 1회 → 업로드/표시)
- [ ] 동호회 생성 → **QR 생성** 표시
- [ ] 다른 계정에서 **QR 스캔 가입**(카메라 권한 팝업 → 스캔 성공)
- [ ] 출석 투표 실시간 반영(두 기기 동시)
- [ ] 팀 편성(가위바위보) → 경기 스코어/승점표
- [ ] 정산 요금 설정 → **참석자 푸시 수신**(백그라운드·종료 상태 각각)
- [ ] 알림 탭 → 정산 화면으로 딥링크 이동
- [ ] **토스/카카오페이 송금** 시트(앱 있으면 열림, 없으면 복사 폴백)
- [ ] 채팅 실시간 송수신, 공지 게시/수신
- [ ] 다크모드 토글, 세로/가로 회전
- [ ] 포그라운드 상태에서 알림 인앱 배너 표시

---

## 10. 리스크 & 주의

- **토스/카카오페이 딥링크는 비공식**: 앱 버전·정책에 따라 자동 채움이 안 될 수 있음.
  현재 설계는 "열기 시도 → 실패 시 계좌·금액 복사"라 iOS에서도 안전. (카카오페이는 공개
  프리필 스킴이 없어 "복사 후 앱 열기"가 정상 동작.)
- **`GoogleService-Info.plist`/`firebase_options.dart`는 커밋 금지**(현재 gitignore 유지).
  저장소엔 자리표시자/문서만 둔다.
- **시뮬레이터 한계**: 푸시·카메라는 실기기에서 최종 확인.
- **Google 로그인 스킴 누락 시 증상**: 로그인 창은 뜨지만 인증 후 앱으로 돌아오지 못하고
  멈춤 → 3-2 반영으로 해결.

---

_이 문서는 iOS 대응 착수 전 합의용 기획서입니다. 1단계(코드 선반영)부터 진행하되, 각
사용자 담당 단계는 "완료" 회신을 받고 다음으로 넘어갑니다._
