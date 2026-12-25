import '../services/native_platform_service.dart';

class PermissionRepository {
  PermissionRepository({required this._nativeService});

  final NativePlatformService _nativeService;

  Future<bool> hasAllFilesAccess() => _nativeService.hasStoragePermission();

  Future<bool> requestAllFilesAccess() =>
      _nativeService.requestStoragePermission();

  Future<void> openAppSettings() => _nativeService.openAppSettings();
}
