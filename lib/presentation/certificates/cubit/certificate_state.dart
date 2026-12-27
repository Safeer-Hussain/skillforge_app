import '../../../core/utils/qr_code_encoder.dart';
import '../../../data/models/certificate_model.dart';

/// Immutable state for the Verified PDF Certificate Generator studio.
class CertificateState {
  final bool isLoading;
  final bool isExporting;
  final List<CertificateModel> certificates;
  final CertificateModel? selectedCertificate;
  final QrMatrix? selectedQrMatrix;
  final String? lastExportedPath;
  final int? lastExportSizeBytes;
  final CertificateVerificationResult? verificationResult;
  final String? errorMessage;

  const CertificateState({
    this.isLoading = false,
    this.isExporting = false,
    this.certificates = const [],
    this.selectedCertificate,
    this.selectedQrMatrix,
    this.lastExportedPath,
    this.lastExportSizeBytes,
    this.verificationResult,
    this.errorMessage,
  });

  CertificateState copyWith({
    bool? isLoading,
    bool? isExporting,
    List<CertificateModel>? certificates,
    CertificateModel? selectedCertificate,
    bool clearSelected = false,
    QrMatrix? selectedQrMatrix,
    bool clearQrMatrix = false,
    String? lastExportedPath,
    int? lastExportSizeBytes,
    bool clearExportInfo = false,
    CertificateVerificationResult? verificationResult,
    bool clearVerification = false,
    String? errorMessage,
  }) {
    return CertificateState(
      isLoading: isLoading ?? this.isLoading,
      isExporting: isExporting ?? this.isExporting,
      certificates: certificates ?? this.certificates,
      selectedCertificate: clearSelected
          ? null
          : (selectedCertificate ?? this.selectedCertificate),
      selectedQrMatrix: clearQrMatrix
          ? null
          : (selectedQrMatrix ?? this.selectedQrMatrix),
      lastExportedPath: clearExportInfo
          ? null
          : (lastExportedPath ?? this.lastExportedPath),
      lastExportSizeBytes: clearExportInfo
          ? null
          : (lastExportSizeBytes ?? this.lastExportSizeBytes),
      verificationResult: clearVerification
          ? null
          : (verificationResult ?? this.verificationResult),
      errorMessage: errorMessage,
    );
  }
}
