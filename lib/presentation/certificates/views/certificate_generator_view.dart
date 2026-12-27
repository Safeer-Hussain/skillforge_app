import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/app_feedback.dart';
import '../../../data/models/certificate_model.dart';
import '../cubit/certificate_cubit.dart';
import '../cubit/certificate_state.dart';
import '../widgets/qr_code_widget.dart';

/// Studio for generating, verifying, and exporting HMAC-SHA256 signed PDF 1.4
/// digital certificates with embedded scannable QR verification hashes.
class CertificateGeneratorView extends StatelessWidget {
  const CertificateGeneratorView({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return BlocConsumer<CertificateCubit, CertificateState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          AppFeedback.showError(context, state.errorMessage!);
        }
      },
      builder: (context, state) {
        return Scaffold(
          backgroundColor: cs.surface,
          appBar: AppBar(
            toolbarHeight: isLandscape ? 36 : 48,
            title: Text(
              'Verified PDF Certificate Studio',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isLandscape ? 13 : 16,
                fontWeight: FontWeight.bold,
                color: cs.onSurface,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Verify Signature or URI',
                icon: Icon(
                  Icons.verified_user_outlined,
                  size: isLandscape ? 18 : 20,
                  color: cs.primary,
                ),
                onPressed: state.selectedCertificate == null
                    ? null
                    : () =>
                          _showVerifyModal(context, state.selectedCertificate!),
              ),
              IconButton(
                tooltip: 'Copy Certificate JSON',
                icon: Icon(
                  Icons.data_object_outlined,
                  size: isLandscape ? 18 : 20,
                  color: cs.secondary,
                ),
                onPressed: state.selectedCertificate == null
                    ? null
                    : () {
                        Clipboard.setData(
                          ClipboardData(
                            text: state.selectedCertificate!.toJsonString(),
                          ),
                        );
                        AppFeedback.showSuccess(
                          context,
                          'Copied signed certificate JSON metadata to clipboard.',
                        );
                      },
              ),
              const SizedBox(width: 4),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'fab_certificate_issue',
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
            elevation: 4,
            icon: const Icon(Icons.workspace_premium_outlined, size: 20),
            label: Text(
              'Issue Certificate',
              style: TextStyle(
                fontSize: isLandscape ? 11 : 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            onPressed: () => _showIssueCertificateModal(context),
          ),
          body: state.isLoading
              ? Center(child: CircularProgressIndicator(color: cs.primary))
              : state.selectedCertificate == null
              ? _buildEmptyState(context)
              : isLandscape
              ? _buildLandscapeLayout(context, state)
              : _buildPortraitLayout(context, state),
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.workspace_premium_outlined,
              size: 48,
              color: cs.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              'No verified certificates issued yet.',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Tap Issue Certificate to generate an HMAC-SHA256 signed PDF credential.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPortraitLayout(BuildContext context, CertificateState state) {
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildCertificatePreviewCard(context, state),
          const SizedBox(height: 12),
          _buildActionButtonsCard(context, state),
          if (state.verificationResult != null) ...[
            const SizedBox(height: 12),
            _buildVerificationBanner(context, state),
          ],
          if (state.lastExportedPath != null) ...[
            const SizedBox(height: 12),
            _buildExportStatusBanner(context, state),
          ],
          const SizedBox(height: 14),
          _buildSavedCertificatesSection(context, state),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildLandscapeLayout(BuildContext context, CertificateState state) {
    final cs = Theme.of(context).colorScheme;

    return Row(
      children: [
        // Left Pane: Executive Certificate Preview with QR Code
        Expanded(
          flex: 6,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCertificatePreviewCard(context, state, compact: true),
                if (state.verificationResult != null) ...[
                  const SizedBox(height: 10),
                  _buildVerificationBanner(context, state),
                ],
                const SizedBox(height: 68),
              ],
            ),
          ),
        ),
        Container(width: 1, color: cs.outlineVariant),
        // Right Pane: Export Controls, Verification & Credential Registry
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildActionButtonsCard(context, state),
                if (state.lastExportedPath != null) ...[
                  const SizedBox(height: 10),
                  _buildExportStatusBanner(context, state),
                ],
                const SizedBox(height: 12),
                _buildSavedCertificatesSection(context, state),
                const SizedBox(height: 68),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCertificatePreviewCard(
    BuildContext context,
    CertificateState state, {
    bool compact = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    final cert = state.selectedCertificate!;
    final qr = state.selectedQrMatrix;

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.primary, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Band
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 16,
              vertical: compact ? 10 : 12,
            ),
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              border: Border(
                bottom: BorderSide(color: cs.primary.withValues(alpha: 0.4)),
              ),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.asset(
                    'assets/images/certificate_seal.png',
                    width: compact ? 30 : 38,
                    height: compact ? 30 : 38,
                    fit: BoxFit.cover,
                    errorBuilder: (ctx, err, stack) => Icon(
                      Icons.verified,
                      size: compact ? 26 : 32,
                      color: cs.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SKILLFORGE VERIFIED CREDENTIAL',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compact ? 10 : 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.1,
                          color: cs.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        '${cert.id}  |  ${cert.difficulty}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: compact ? 9.5 : 10.5,
                          color: cs.onPrimaryContainer.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: cs.secondaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${cert.scorePercent}%',
                    style: TextStyle(
                      fontSize: compact ? 11 : 12,
                      fontWeight: FontWeight.bold,
                      color: cs.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Certificate Body
          Padding(
            padding: EdgeInsets.all(compact ? 12 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'AWARDED TO',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  cert.recipientName,
                  style: TextStyle(
                    fontSize: compact ? 18 : 22,
                    fontWeight: FontWeight.bold,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  cert.trackTitle,
                  style: TextStyle(
                    fontSize: compact ? 13 : 14.5,
                    fontWeight: FontWeight.w600,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _metaChip(
                      context,
                      Icons.bolt_outlined,
                      '+${cert.xpEarned} XP',
                      cs.secondary,
                    ),
                    _metaChip(
                      context,
                      Icons.calendar_today_outlined,
                      _formatDate(cert.issuedAt),
                      cs.tertiary,
                    ),
                    _metaChip(
                      context,
                      Icons.lock_outline,
                      'HMAC-SHA256',
                      cs.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(color: cs.outlineVariant, height: 1),
                const SizedBox(height: 12),

                // Cryptographic Seal + Scannable QR Code Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'HMAC-SHA256 SIGNATURE DIGEST',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: cs.surface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: cs.outlineVariant),
                            ),
                            child: SelectableText(
                              cert.hmacSignature.toUpperCase(),
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: compact ? 9 : 10,
                                height: 1.35,
                                color: cs.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'VERIFICATION URI',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            cert.verificationUri,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 9,
                              color: cs.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (qr != null)
                      Column(
                        children: [
                          QrCodeWidget(matrix: qr, size: compact ? 102 : 118),
                          const SizedBox(height: 4),
                          Text(
                            'QR v${qr.version} (${qr.size}x${qr.size})',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaChip(
    BuildContext context,
    IconData icon,
    String text,
    Color accent,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: accent),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtonsCard(BuildContext context, CertificateState state) {
    final cs = Theme.of(context).colorScheme;
    final cubit = context.read<CertificateCubit>();
    final cert = state.selectedCertificate!;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: cs.primary,
              foregroundColor: cs.onPrimary,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: state.isExporting
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: cs.onPrimary,
                    ),
                  )
                : const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: Text(
              state.isExporting
                  ? 'Rendering Vector PDF 1.4...'
                  : 'Export Verified PDF Certificate',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
            onPressed: state.isExporting
                ? null
                : () async {
                    final outcome = await cubit.exportSelectedPdf();
                    if (context.mounted && outcome != null) {
                      final kb = (outcome.fileSizeBytes / 1024).toStringAsFixed(
                        1,
                      );
                      AppFeedback.showSuccess(
                        context,
                        'Exported PDF ($kb KB): ${outcome.updatedCertificate.safePdfFileName}',
                      );
                    }
                  },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: cs.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: Icon(Icons.link_outlined, size: 16, color: cs.primary),
                label: Text(
                  'Copy Verify URI',
                  style: TextStyle(fontSize: 11.5, color: cs.onSurface),
                ),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: cert.verificationUri));
                  AppFeedback.showSuccess(
                    context,
                    'Copied verification URI to clipboard.',
                  );
                },
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: cs.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: Icon(Icons.copy_outlined, size: 16, color: cs.secondary),
                label: Text(
                  'Copy HMAC Hash',
                  style: TextStyle(fontSize: 11.5, color: cs.onSurface),
                ),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: cert.hmacSignature));
                  AppFeedback.showSuccess(
                    context,
                    'Copied HMAC-SHA256 digest to clipboard.',
                  );
                },
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: cs.primary.withValues(alpha: 0.6)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: Icon(
                  Icons.verified_user_outlined,
                  size: 16,
                  color: cs.primary,
                ),
                label: Text(
                  'Verify Integrity',
                  style: TextStyle(fontSize: 11.5, color: cs.primary),
                ),
                onPressed: () => _showVerifyModal(context, cert),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVerificationBanner(
    BuildContext context,
    CertificateState state,
  ) {
    final cs = Theme.of(context).colorScheme;
    final res = state.verificationResult!;
    final accent = res.isValid ? cs.primary : cs.error;
    final bg = res.isValid
        ? cs.primaryContainer.withValues(alpha: 0.3)
        : cs.errorContainer.withValues(alpha: 0.3);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            res.isValid ? Icons.verified_outlined : Icons.gpp_bad_outlined,
            size: 20,
            color: accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  res.isValid
                      ? 'Signature Authentic (HMAC-SHA256 Match)'
                      : 'Verification Failed (Tamper Detected)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  res.reason,
                  style: TextStyle(fontSize: 11, color: cs.onSurface),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Dismiss verification status',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            icon: Icon(Icons.close, size: 16, color: cs.onSurfaceVariant),
            onPressed: () =>
                context.read<CertificateCubit>().clearVerification(),
          ),
        ],
      ),
    );
  }

  Widget _buildExportStatusBanner(
    BuildContext context,
    CertificateState state,
  ) {
    final cs = Theme.of(context).colorScheme;
    final sizeText = state.lastExportSizeBytes != null
        ? ' (${(state.lastExportSizeBytes! / 1024).toStringAsFixed(1)} KB)'
        : '';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.primary.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, size: 18, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Saved Verified PDF Artifact$sizeText',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  state.lastExportedPath!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 9.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy PDF file path',
            icon: Icon(
              Icons.content_copy_outlined,
              size: 16,
              color: cs.onSurfaceVariant,
            ),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: state.lastExportedPath!));
              AppFeedback.showInfo(context, 'Copied PDF path to clipboard.');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSavedCertificatesSection(
    BuildContext context,
    CertificateState state,
  ) {
    final cs = Theme.of(context).colorScheme;
    final cubit = context.read<CertificateCubit>();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'ISSUED CREDENTIAL REGISTRY',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                '${state.certificates.length} Sealed',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: cs.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: state.certificates.length,
            separatorBuilder: (context, index) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final item = state.certificates[index];
              final isSelected = state.selectedCertificate?.id == item.id;
              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => cubit.selectCertificate(item),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? cs.primaryContainer.withValues(alpha: 0.25)
                        : cs.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected ? cs.primary : cs.outlineVariant,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSelected
                            ? Icons.workspace_premium
                            : Icons.workspace_premium_outlined,
                        size: 20,
                        color: isSelected ? cs.primary : cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.trackTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isSelected ? cs.primary : cs.onSurface,
                              ),
                            ),
                            Text(
                              '${item.recipientName}  |  ${item.scorePercent}%  |  ${item.shortSignature}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 9.5,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!item.isPreset)
                        IconButton(
                          tooltip: 'Delete custom certificate',
                          icon: Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: cs.error,
                          ),
                          onPressed: () {
                            cubit.deleteCertificate(item.id);
                            AppFeedback.showInfo(
                              context,
                              'Removed credential ${item.id}.',
                            );
                          },
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showIssueCertificateModal(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cubit = context.read<CertificateCubit>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return _IssueCertificateForm(
          onIssue:
              ({
                required String recipientName,
                required String trackTitle,
                required String difficulty,
                required int scorePercent,
                required int xpEarned,
              }) async {
                final issued = await cubit.issueCertificate(
                  recipientName: recipientName,
                  trackTitle: trackTitle,
                  difficulty: difficulty,
                  scorePercent: scorePercent,
                  xpEarned: xpEarned,
                );
                if (sheetContext.mounted) {
                  Navigator.of(sheetContext).pop();
                }
                if (context.mounted && issued != null) {
                  AppFeedback.showSuccess(
                    context,
                    'Signed certificate ${issued.id} with HMAC-SHA256.',
                  );
                }
              },
        );
      },
    );
  }

  void _showVerifyModal(BuildContext context, CertificateModel cert) {
    final cs = Theme.of(context).colorScheme;
    final cubit = context.read<CertificateCubit>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return _VerifyCertificateForm(
          initialValue: cert.verificationUri,
          onVerify: (input) {
            cubit.verifyInput(input);
            Navigator.of(sheetContext).pop();
          },
        );
      },
    );
  }

  String _formatDate(DateTime date) {
    final utc = date.toUtc();
    return '${utc.year.toString().padLeft(4, '0')}-'
        '${utc.month.toString().padLeft(2, '0')}-'
        '${utc.day.toString().padLeft(2, '0')}';
  }
}

class _IssueCertificateForm extends StatefulWidget {
  final Future<void> Function({
    required String recipientName,
    required String trackTitle,
    required String difficulty,
    required int scorePercent,
    required int xpEarned,
  })
  onIssue;

  const _IssueCertificateForm({required this.onIssue});

  @override
  State<_IssueCertificateForm> createState() => _IssueCertificateFormState();
}

class _IssueCertificateFormState extends State<_IssueCertificateForm> {
  final _formKey = GlobalKey<FormState>();
  final _recipientController = TextEditingController();
  final _trackController = TextEditingController();
  final _scoreController = TextEditingController(text: '92');
  final _xpController = TextEditingController(text: '1200');
  String _difficulty = 'Staff/Principal';

  @override
  void dispose() {
    _recipientController.dispose();
    _trackController.dispose();
    _scoreController.dispose();
    _xpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Issue Verified Certificate',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: cs.onSurfaceVariant),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _recipientController,
                  decoration: InputDecoration(
                    labelText: 'Recipient Name',
                    hintText: 'e.g., Safeer Hussain',
                    filled: true,
                    fillColor: cs.surface,
                    errorStyle: TextStyle(color: cs.error),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Recipient name is required';
                    }
                    if (val.trim().length < 2) {
                      return 'Name must be at least 2 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _trackController,
                  decoration: InputDecoration(
                    labelText: 'Track / Certification Title',
                    hintText: 'e.g., Applied LLM Architecture',
                    filled: true,
                    fillColor: cs.surface,
                    errorStyle: TextStyle(color: cs.error),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Track title is required';
                    }
                    if (val.trim().length < 4) {
                      return 'Track title must be at least 4 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _difficulty,
                  dropdownColor: cs.surfaceContainerHighest,
                  decoration: InputDecoration(
                    labelText: 'Certification Tier',
                    filled: true,
                    fillColor: cs.surface,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Associate',
                      child: Text('Associate'),
                    ),
                    DropdownMenuItem(value: 'Senior', child: Text('Senior')),
                    DropdownMenuItem(
                      value: 'Staff/Principal',
                      child: Text('Staff/Principal'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _difficulty = val);
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _scoreController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Score (%)',
                          filled: true,
                          fillColor: cs.surface,
                          errorStyle: TextStyle(color: cs.error),
                        ),
                        validator: (val) {
                          final parsed = int.tryParse(val?.trim() ?? '');
                          if (parsed == null || parsed < 80 || parsed > 100) {
                            return 'Enter 80 to 100';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _xpController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'XP Earned',
                          filled: true,
                          fillColor: cs.surface,
                          errorStyle: TextStyle(color: cs.error),
                        ),
                        validator: (val) {
                          final parsed = int.tryParse(val?.trim() ?? '');
                          if (parsed == null || parsed < 0) {
                            return 'Enter >= 0';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: cs.primary,
                    foregroundColor: cs.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.lock_outline, size: 18),
                  label: const Text('Sign & Issue Certificate'),
                  onPressed: () {
                    if (_formKey.currentState?.validate() ?? false) {
                      widget.onIssue(
                        recipientName: _recipientController.text.trim(),
                        trackTitle: _trackController.text.trim(),
                        difficulty: _difficulty,
                        scorePercent: int.parse(_scoreController.text.trim()),
                        xpEarned: int.parse(_xpController.text.trim()),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VerifyCertificateForm extends StatefulWidget {
  final String initialValue;
  final ValueChanged<String> onVerify;

  const _VerifyCertificateForm({
    required this.initialValue,
    required this.onVerify,
  });

  @override
  State<_VerifyCertificateForm> createState() => _VerifyCertificateFormState();
}

class _VerifyCertificateFormState extends State<_VerifyCertificateForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _inputController;

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Verify Credential Integrity',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: cs.onSurfaceVariant),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Paste a verification URI or 64-character HMAC-SHA256 signature to verify against the sealed credential payload.',
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _inputController,
                  maxLines: 3,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: cs.onSurface,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Verification URI or HMAC-SHA256 Hash',
                    filled: true,
                    fillColor: cs.surface,
                    errorStyle: TextStyle(color: cs.error),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Verification URI or HMAC hash is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: cs.primary,
                    foregroundColor: cs.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.verified_user_outlined, size: 18),
                  label: const Text('Run HMAC-SHA256 Verification'),
                  onPressed: () {
                    if (_formKey.currentState?.validate() ?? false) {
                      widget.onVerify(_inputController.text.trim());
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
