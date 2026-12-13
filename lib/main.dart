import 'dart:io';

import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'screens/home_screen.dart';
import 'services/document_store.dart';
import 'services/ocr_service.dart';
import 'state/app_state.dart';

const appTitle = 'Quét Tài Liệu';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final state = AppState(
    store: DocumentStore(Directory(p.join(support.path, 'documents'))),
    ocr: MlKitOcrEngine(),
    scan: scanWithDevice,
  );
  runApp(ScanApp(state: state));
  await state.load();
}

/// Máy quét của hệ điều hành: VisionKit trên iPhone, ML Kit trên Android.
/// Cả hai tự tìm viền giấy, cắt và làm phẳng ngay trên máy.
Future<List<String>?> scanWithDevice(ScanSource source) async {
  final result = await CunningDocumentScanner.scanDocuments(
    scannerSource: source == ScanSource.camera ? ScannerSource.camera : ScannerSource.gallery,
    iosScannerOptions: IosScannerOptions(
      imageFormat: IosImageFormat.jpg,
      jpgCompressionQuality: 0.92,
      showFilterBar: false,
    ),
  );
  return result?.images;
}

class ScanApp extends StatelessWidget {
  const ScanApp({super.key, required this.state, this.fontFamily});

  final AppState state;

  /// Chỉ dùng khi chụp ảnh màn hình trong kiểm thử.
  final String? fontFamily;

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF1E6FD9);
    return MaterialApp(
      title: appTitle,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        fontFamily: fontFamily,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
        fontFamily: fontFamily,
        useMaterial3: true,
      ),
      home: HomeScreen(state: state),
    );
  }
}
