import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import '../theme/app_theme.dart';
import 'editor/postwrite/postwrite_screen.dart';
import 'editor/service/node_component_service.dart';
import 'upload/upload_service.dart';
import 'upload/upload_service_interface.dart';
import 'upload/config/upload_config.dart';
import 'upload/backend/server_upload_backend.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // UploadService 초기화
  final uploadService = UploadService();
  final backend = ServerUploadBackend(
    dio: Dio(),
    getUsername: () async => null, // TODO: 실제 사용자명 가져오기
    baseUrl: '/api/images/upload', // TODO: 실제 업로드 URL 설정
  );
  final uploadConfig = UploadConfig(backend: backend);
  await uploadService.initialize(uploadConfig);

  runApp(MyApp(uploadService: uploadService));
}

class MyApp extends StatelessWidget {
  final UploadService uploadService;

  const MyApp({super.key, required this.uploadService});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // ✅ 일부 컴포넌트는 UploadService(구현체)로, 일부는 IUploadService(인터페이스)로 읽는다.
        // 같은 인스턴스를 두 타입으로 모두 제공해야 ProviderNotFoundError가 발생하지 않는다.
        ChangeNotifierProvider<UploadService>.value(value: uploadService),
        ChangeNotifierProvider<IUploadService>.value(value: uploadService),
        ChangeNotifierProvider.value(value: NodeComponentService()),
      ],
      child: MaterialApp(
        title: 'Flutter Demo',
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        debugShowCheckedModeBanner: false,
        home: PostwriteScreen(networkMode: false),
      ),
    );
  }
}
