import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    // 앱 시작 시 APNs 원격 알림 등록을 명시적으로 요청한다.
    // 이래야 iOS가 APNs 기기 토큰을 발급하고, firebase_messaging 스위즐링이
    // 그 토큰을 Messaging에 전달해 getAPNSToken()/getToken()이 성공한다.
    // (플러그인 자동 등록 타이밍에만 의존하면 최초 실행 시 APNs 토큰이
    //  준비되지 않아 'apns-token-not-set' 오류가 날 수 있다.)
    application.registerForRemoteNotifications()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
