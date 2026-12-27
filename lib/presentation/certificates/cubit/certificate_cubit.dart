import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/certificate_crypto_engine.dart';
import '../../../core/utils/qr_code_encoder.dart';
import '../../../data/models/certificate_model.dart';
import '../../../data/repositories/certificate_repository.dart';
import 'certificate_state.dart';

/// Orchestrates digital certificate signing, QR matrix encoding,
/// client-side HMAC-SHA256 verification, and vector PDF 1.4 export.
class CertificateCubit extends Cubit<CertificateState> {
  final CertificateRepository repository;

  CertificateCubit({required this.repository})
    : super(const CertificateState()) {
    loadCertificates();
  }

  Future<void> loadCertificates() async {
    emit(state.copyWith(isLoading: true, errorMessage: null));
    try {
      final list = await repository.getCertificates();
      final selected = list.isNotEmpty ? list.first : null;
      final qr = selected != null
          ? QrCodeEncoder.encode(selected.verificationUri)
          : null;

      emit(
        state.copyWith(
          isLoading: false,
          certificates: list,
          selectedCertificate: selected,
          clearSelected: selected == null,
          selectedQrMatrix: qr,
          clearQrMatrix: qr == null,
          clearVerification: true,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: 'Failed to load verified certificates: $e',
        ),
      );
    }
  }

  void selectCertificate(CertificateModel certificate) {
    final qr = QrCodeEncoder.encode(certificate.verificationUri);
    emit(
      state.copyWith(
        selectedCertificate: certificate,
        selectedQrMatrix: qr,
        lastExportedPath: certificate.pdfFilePath,
        clearExportInfo: certificate.pdfFilePath == null,
        clearVerification: true,
        errorMessage: null,
      ),
    );
  }

  Future<CertificateModel?> issueCertificate({
    required String recipientName,
    required String trackTitle,
    required String difficulty,
    required int scorePercent,
    int xpEarned = 500,
    DateTime? issuedAt,
    String? customId,
  }) async {
    try {
      final issued = await repository.issueAndSaveCertificate(
        recipientName: recipientName,
        trackTitle: trackTitle,
        difficulty: difficulty,
        scorePercent: scorePercent,
        xpEarned: xpEarned,
        issuedAt: issuedAt,
        customId: customId,
      );
      final qr = QrCodeEncoder.encode(issued.verificationUri);
      final updatedList = [issued, ...state.certificates];
      emit(
        state.copyWith(
          certificates: updatedList,
          selectedCertificate: issued,
          selectedQrMatrix: qr,
          clearExportInfo: true,
          clearVerification: true,
          errorMessage: null,
        ),
      );
      return issued;
    } catch (e) {
      emit(
        state.copyWith(errorMessage: 'Failed to issue signed certificate: $e'),
      );
      return null;
    }
  }

  Future<CertificateExportOutcome?> exportSelectedPdf({
    Directory? outputDir,
  }) async {
    final selected = state.selectedCertificate;
    if (selected == null) return null;

    emit(state.copyWith(isExporting: true, errorMessage: null));
    try {
      final outcome = await repository.exportCertificatePdf(
        selected,
        outputDir: outputDir,
      );
      final updatedList = state.certificates.map((item) {
        if (item.id == outcome.updatedCertificate.id) {
          return outcome.updatedCertificate;
        }
        return item;
      }).toList();

      emit(
        state.copyWith(
          isExporting: false,
          certificates: updatedList,
          selectedCertificate: outcome.updatedCertificate,
          lastExportedPath: outcome.filePath,
          lastExportSizeBytes: outcome.fileSizeBytes,
          errorMessage: null,
        ),
      );
      return outcome;
    } catch (e) {
      emit(
        state.copyWith(
          isExporting: false,
          errorMessage: 'Failed to export PDF certificate: $e',
        ),
      );
      return null;
    }
  }

  void verifyInput(String? uriOrSignature) {
    final selected = state.selectedCertificate;
    if (selected == null) return;

    final result = CertificateCryptoEngine.verifyCertificate(
      selected,
      uriOrSignature: uriOrSignature,
    );
    emit(state.copyWith(verificationResult: result, errorMessage: null));
  }

  void clearVerification() {
    emit(state.copyWith(clearVerification: true));
  }

  Future<void> deleteCertificate(String id) async {
    try {
      await repository.deleteCertificate(id);
      final remaining = state.certificates.where((c) => c.id != id).toList();
      final nextSelected = state.selectedCertificate?.id == id
          ? (remaining.isNotEmpty ? remaining.first : null)
          : state.selectedCertificate;
      final nextQr = nextSelected != null
          ? QrCodeEncoder.encode(nextSelected.verificationUri)
          : null;

      emit(
        state.copyWith(
          certificates: remaining,
          selectedCertificate: nextSelected,
          clearSelected: nextSelected == null,
          selectedQrMatrix: nextQr,
          clearQrMatrix: nextQr == null,
          clearVerification: true,
          clearExportInfo: nextSelected?.pdfFilePath == null,
          errorMessage: null,
        ),
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Failed to delete certificate: $e'));
    }
  }
}
