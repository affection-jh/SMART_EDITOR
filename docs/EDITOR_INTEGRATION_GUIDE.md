# Smart Editor – 다른 프로젝트 연동 가이드

> 이 문서는 에디터·업로드 모듈을 **다른 Flutter 프로젝트에 복사해 쓸 때** 필요한 절차를 정리한 것입니다.  
> 노션 등에 그대로 붙여 넣어 정리용으로 사용할 수 있습니다.

---

## 1. 개요

| 항목 | 설명 |
|------|------|
| **의존 방향** | 에디터/업로드 모듈은 **main에 의존하지 않음**. 각 프로젝트의 main이 다르므로, 복붙 후 해당 프로젝트의 main에서 한두 줄만 연결하면 됨. |
| **설정 위치** | API 주소는 **문자열로 주입**. `UploadInit.ensureInitialized(apiBaseUrl: '...')`에 넘김. |
| **초기화** | `UploadInit.ensureInitialized()` 한 번 호출 → `UploadService` 반환 → 앱에 넘겨서 사용. |

---

## 2. 복사할 폴더

다른 프로젝트의 `lib/` 아래에 아래 폴더들을 **그대로 복사**합니다.

| 폴더 | 필수 여부 | 설명 |
|------|-----------|------|
| `lib/upload/` | ✅ 필수 | 업로드 서비스, R2 백엔드, 초기화(`upload_init.dart`) 포함. |
| `lib/editor/` | ✅ 필수 | 포스트 작성/읽기 화면, 에디터 컴포넌트, 드래프트 등. |
| `lib/media/` | ✅ 에디터 풀기능 시 | 이미지/비디오 편집, 미디어 피커, 비디오 스펙 등. |
| `lib/theme/` | ⚪ 선택 | 앱 테마. 없으면 해당 프로젝트 테마로 대체 가능. |

- **upload만** 쓰는 경우: `lib/upload/` 만 복사 후, 해당 프로젝트에서 `UploadInit.ensureInitialized()` 및 `UploadConfig` 등만 연결하면 됨.
- **에디터(글쓰기/읽기)까지** 쓰는 경우: `upload` + `editor` + `media` (+ 원하면 `theme`) 복사.

---

## 3. pubspec.yaml 의존성

아래 패키지들이 **이미 있거나 추가**되어 있어야 합니다.

```
dependencies:
  flutter:
    sdk: flutter
  flutter_localizations:
    sdk: flutter
  dio: ^5.9.1
  http: ^1.2.2
  crypto: ^3.0.3
  provider: ^6.1.5+1
  image: ^4.1.7
  video_player: ^2.10.1
  photo_manager: ^3.8.3
  cached_network_image: ^3.4.1
  flutter_cache_manager: ^3.4.1
  photo_view: ^0.15.0
  # 에디터 풀기능 시
  super_editor: 0.3.0-dev.33   # dev_dependencies 쪽일 수 있음
  flutter_svg: ^2.0.9
  intl: ^0.20.2
  shared_preferences: ^2.5.3
  url_launcher: ^6.2.5
  webview_flutter: ^4.9.0
  # 등 (기존 smart_editor pubspec 참고)
```

- **upload만** 쓸 때: `dio`, `http`, `crypto`, `flutter` 정도면 됨.
- **에디터**까지 쓸 때: 위 목록 + `super_editor`, `provider`, `cached_network_image`, `photo_view`, `video_player` 등 에디터/미디어에서 쓰는 패키지 추가.

---

## 4. API 주소 설정 (문자열 주입)

업로드(R2)용 API 주소는 **문자열로 주입**합니다. `ensureInitialized` 호출 시 `apiBaseUrl` 인자로 넘깁니다.

```dart
// 호스트 앱의 설정(config, env 등)에서 URL을 가져와 사용
const apiBaseUrl = 'https://your-api.com';

final uploadService = await UploadInit.ensureInitialized(
  apiBaseUrl: apiBaseUrl,
);
```

- URL은 호스트 앱이 관리합니다. (config 파일, Dart-define, 빌드 시 치환 등)
- `apiBaseUrl`이 비어 있으면 R2 API 호출이 실패합니다.

---

## 5. main에서 할 일 (한두 줄만)

```dart
import 'upload/upload_init.dart';
import 'upload/service/upload_service.dart';

// 호스트 앱에서 API URL 설정 (config, env 등에서 가져와도 됨)
const apiBaseUrl = 'https://your-api.com';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final uploadService = await UploadInit.ensureInitialized(
    apiBaseUrl: apiBaseUrl,
  );
  runApp(MyApp(uploadService: uploadService));
}
```

- `UploadInit.ensureInitialized(apiBaseUrl: ...)`가 Dio·R2 백엔드·UploadService를 생성해 반환합니다.
- 반환된 `uploadService`를 `MyApp`(또는 라우터)에 넘겨, `PostwriteScreen` 등에서 사용하면 됩니다.

---

## 6. 앱에서 에디터 화면 연결

- **글쓰기 화면**: `PostwriteScreen`에 `uploadService`, `onPublish`, `networkMode` 등 넘김.
- **글 읽기 화면**: `PostReaderScreen`에 `draft`, `onEdit` 등 넘김.
- **발행 콜백**: `onPublish`에서 `title`, `thumbnailImageUrl`, `accessLevel`, `exportedJson`, `isEditMode`, `existingPostId` 받아서, 서버 생성/수정 API 호출 후 필요 시 `PostReaderScreen`으로 이동.

예시 (해당 프로젝트 main과 동일한 패턴):

```dart
home: PostwriteScreen(
  networkMode: true,
  enableAutoSave: true,
  draftData: null, // 또는 DraftData
  onPublish: onPublish,
  uploadService: uploadService,
  autoSaveInterval: const Duration(seconds: 30),
),
```

- 테마, 로컬라이즈, 라우팅은 **해당 프로젝트 구조**에 맞게 구성하면 됩니다.

---

## 7. 서버 API (R2 사용 시)

upload 모듈은 아래 3개 API를 **baseUrl + 경로**로 호출합니다. (경로는 기본값 기준)

| 역할 | 메서드 | 경로 (기본) | 비고 |
|------|--------|-------------|------|
| R2 설정 조회 | GET | `/api/r2/config` | endpoint, bucket, accessKeyId, secretAccessKey, region, publicUrl 등 |
| 업로드 키 발급 | POST | `/api/r2/upload-keys` | body: `files`, `pathPrefix`(선택) |
| 메타데이터 등록 | POST | `/api/r2/register-uploaded` | body: `images`, `videos` |

- 경로를 바꾸고 싶으면 `R2UploadBackend.fromDio(configPath: '...', uploadKeysPath: '...', registerPath: '...')` 로 지정.  
- **main에 설정 두지 않기**를 유지하려면, `UploadInit` 내부에서 `fromDio` 호출 시 환경 변수나 별도 config에서 경로를 읽어오도록 확장하면 됨.

---

## 8. 체크리스트 (노션 To-do용)

- [ ] `lib/upload/`, `lib/editor/` (필요 시 `lib/media/`, `lib/theme/`) 복사
- [ ] `pubspec.yaml`에 의존성 추가 후 `flutter pub get`
- [ ] `apiBaseUrl` 문자열을 `ensureInitialized`에 전달 (config/env에서 로드 가능)
- [ ] main에서 `UploadInit.ensureInitialized()` 호출 후 `uploadService`를 앱에 전달
- [ ] `PostwriteScreen` / `PostReaderScreen`에 `uploadService`, `onPublish` 등 연결
- [ ] 서버에 `/api/r2/config`, `/api/r2/upload-keys`, `/api/r2/register-uploaded` 구현 여부 확인

---

## 9. 요약

| 목표 | 방법 |
|------|------|
| **API 주소 주입** | `ensureInitialized(apiBaseUrl: '...')`로 문자열 전달. 호스트 앱 config에서 관리. |
| **다른 프로젝트에서 그대로 쓰기** | upload/editor(필요 시 media, theme) 폴더 복사 → 의존성 추가 → apiBaseUrl 주입 → main에서 초기화 → 화면 연결. |
| **에디터만/업로드만 쓰기** | 업로드만: `upload/` + 초기화. 에디터까지: `upload` + `editor` + `media` 복사 후 위 절차 동일. |

이 가이드만 따라 하면, **main을 각 프로젝트에 맞게 두고** 에디터·업로드는 그대로 복붙해서 쓸 수 있습니다.
