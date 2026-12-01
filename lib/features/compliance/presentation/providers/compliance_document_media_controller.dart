import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mime/mime.dart';

import '../../../../core/constants/app_strings.dart';
import '../../domain/repositories/compliance_document_media_repository.dart';
import '../../domain/usecases/pick_compliance_document_file_usecase.dart';
import '../document_center_strings.dart';

class ComplianceDocumentMediaController extends ChangeNotifier {
  ComplianceDocumentMediaController(
    this._pickFileUseCase, {
    this.enforceFileRequirements = false,
  });

  final PickComplianceDocumentFileUseCase _pickFileUseCase;
  final bool enforceFileRequirements;
  File? _selectedFile;
  String? _selectedFileName;
  int? _selectedFileSize;
  bool _isSelectedFileImage = false;
  bool _isPicking = false;
  bool _isDisposed = false;
  String? _errorMessage;

  File? get selectedFile => _selectedFile;
  String? get selectedFileName => _selectedFileName;
  int? get selectedFileSize => _selectedFileSize;
  bool get isSelectedFileImage => _isSelectedFileImage;
  bool get isPicking => _isPicking;
  String? get errorMessage => _errorMessage;

  Future<void> pickFile(ComplianceDocumentFileSource source) async {
    if (_isDisposed || _isPicking) {
      return;
    }
    _isPicking = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final pickedFile = await _pickFileUseCase(source);
      if (_isDisposed || pickedFile == null) return;
      final file = File(pickedFile.path);
      final name = pickedFile.displayName;
      var isImage = source != ComplianceDocumentFileSource.pdf;
      int? fileSize;
      if (enforceFileRequirements ||
          source == ComplianceDocumentFileSource.files) {
        final contentType = lookupMimeType(name);
        if (contentType != 'image/jpeg' &&
            contentType != 'image/png' &&
            contentType != 'application/pdf') {
          _errorMessage = DocumentCenterStrings.uploadFileTypeError;
          return;
        }
        fileSize = await file.length();
        if (_isDisposed) return;
        if (fileSize > 20 * 1024 * 1024) {
          _errorMessage = DocumentCenterStrings.uploadFileSizeError;
          return;
        }
        isImage = contentType != 'application/pdf';
      }
      _selectedFile = file;
      _selectedFileName = name;
      _selectedFileSize = fileSize;
      _isSelectedFileImage = isImage;
    } on PlatformException catch (error) {
      if (!_isDisposed) {
        final code = error.code.toLowerCase();
        _errorMessage =
            source == ComplianceDocumentFileSource.camera &&
                code.contains('camera') &&
                (code.contains('denied') || code.contains('restricted'))
            ? AppStrings.complianceCameraPermissionRequired
            : _pickError(source);
      }
    } catch (_) {
      if (!_isDisposed) {
        _errorMessage = _pickError(source);
      }
    } finally {
      if (!_isDisposed) {
        _isPicking = false;
        notifyListeners();
      }
    }
  }

  String _pickError(ComplianceDocumentFileSource source) => switch (source) {
    ComplianceDocumentFileSource.camera => AppStrings.complianceCameraOpenError,
    ComplianceDocumentFileSource.gallery => AppStrings.compliancePickImageError,
    ComplianceDocumentFileSource.pdf => AppStrings.compliancePickPdfError,
    ComplianceDocumentFileSource.files =>
      DocumentCenterStrings.pickDocumentError,
  };

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
