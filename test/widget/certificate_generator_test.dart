import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:skill_forge_app/core/theme/app_theme.dart';
import 'package:skill_forge_app/core/utils/certificate_crypto_engine.dart';
import 'package:skill_forge_app/data/models/certificate_model.dart';
import 'package:skill_forge_app/data/repositories/certificate_repository.dart';
import 'package:skill_forge_app/presentation/certificates/cubit/certificate_cubit.dart';
import 'package:skill_forge_app/presentation/certificates/views/certificate_generator_view.dart';
import 'package:skill_forge_app/presentation/certificates/widgets/qr_code_widget.dart';

class MockCertificateRepository extends Mock implements CertificateRepository {}

class FakeCertificateModel extends Fake implements CertificateModel {}

void main() {
  setUpAll(() {
    registerFallbackValue(FakeCertificateModel());
  });

  late MockCertificateRepository mockRepository;
  late CertificateModel presetCert;

  setUp(() {
    mockRepository = MockCertificateRepository();
    presetCert = CertificateCryptoEngine.issueCertificate(
      customId: 'SF-CERT-FLTR2026',
      recipientName: 'Safeer Hussain',
      trackTitle: 'Flutter Engine & RenderObject Internals',
      difficulty: 'Staff/Principal',
      scorePercent: 96,
      xpEarned: 1800,
      issuedAt: DateTime.utc(2026, 12, 27, 9, 0, 0),
      isPreset: true,
    );

    when(() => mockRepository.getCertificates())
        .thenAnswer((_) async => [presetCert]);
    when(() => mockRepository.deleteCertificate(any()))
        .thenAnswer((_) async {});
  });

  Widget createTestWidget({
    ThemeMode themeMode = ThemeMode.dark,
    required Widget child,
  }) {
    return BlocProvider<CertificateCubit>(
      create: (_) => CertificateCubit(repository: mockRepository),
      child: MaterialApp(
        theme: AppTheme.lightTheme(),
        darkTheme: AppTheme.darkTheme(),
        themeMode: themeMode,
        home: child,
      ),
    );
  }

  group('CertificateGeneratorView Widget Tests (Sprint 5)', () {
    testWidgets('Renders certificate preview, QR widget, actions & heroTag', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(child: const CertificateGeneratorView()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Verified PDF Certificate Studio'), findsOneWidget);
      expect(find.text('SKILLFORGE VERIFIED CREDENTIAL'), findsOneWidget);
      expect(find.text('Safeer Hussain'), findsOneWidget);
      expect(find.byType(QrCodeWidget), findsOneWidget);
      expect(find.text('Export Verified PDF Certificate'), findsOneWidget);
      expect(find.text('ISSUED CREDENTIAL REGISTRY'), findsOneWidget);

      final fabFinder = find.byType(FloatingActionButton);
      expect(fabFinder, findsOneWidget);
      final fab = tester.widget<FloatingActionButton>(fabFinder);
      expect(fab.heroTag, 'fab_certificate_issue');

      expect(tester.takeException(), isNull);
    });

    testWidgets('Validates and issues a newly signed certificate', (
      tester,
    ) async {
      final newlyIssued = CertificateCryptoEngine.issueCertificate(
        customId: 'SF-CERT-NEW77',
        recipientName: 'Ada Lovelace',
        trackTitle: 'Distributed Consensus Mastery',
        difficulty: 'Staff/Principal',
        scorePercent: 98,
        xpEarned: 1500,
        issuedAt: DateTime.utc(2026, 12, 27, 12, 0, 0),
      );

      when(
        () => mockRepository.issueAndSaveCertificate(
          recipientName: any(named: 'recipientName'),
          trackTitle: any(named: 'trackTitle'),
          difficulty: any(named: 'difficulty'),
          scorePercent: any(named: 'scorePercent'),
          xpEarned: any(named: 'xpEarned'),
          issuedAt: any(named: 'issuedAt'),
          customId: any(named: 'customId'),
        ),
      ).thenAnswer((_) async => newlyIssued);

      await tester.pumpWidget(
        createTestWidget(child: const CertificateGeneratorView()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.text('Issue Verified Certificate'), findsOneWidget);

      // Submit empty form -> inline validation errors
      await tester.tap(find.text('Sign & Issue Certificate'));
      await tester.pumpAndSettle();

      expect(find.text('Recipient name is required'), findsOneWidget);
      expect(find.text('Track title is required'), findsOneWidget);

      // Enter valid data and submit
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Recipient Name'),
        'Ada Lovelace',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Track / Certification Title'),
        'Distributed Consensus Mastery',
      );
      await tester.tap(find.text('Sign & Issue Certificate'));
      await tester.pumpAndSettle();

      expect(find.text('Ada Lovelace'), findsWidgets);
      verify(
        () => mockRepository.issueAndSaveCertificate(
          recipientName: 'Ada Lovelace',
          trackTitle: 'Distributed Consensus Mastery',
          difficulty: 'Staff/Principal',
          scorePercent: 92,
          xpEarned: 1200,
          issuedAt: any(named: 'issuedAt'),
          customId: any(named: 'customId'),
        ),
      ).called(1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Verifies authentic URI and detects tampered hash', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(child: const CertificateGeneratorView()),
      );
      await tester.pumpAndSettle();

      // Open verify modal via AppBar action
      await tester.tap(find.byTooltip('Verify Signature or URI'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Run HMAC-SHA256 Verification'));
      await tester.pumpAndSettle();

      expect(
        find.text('Signature Authentic (HMAC-SHA256 Match)'),
        findsOneWidget,
      );

      // Tamper test
      await tester.tap(find.byTooltip('Verify Signature or URI'));
      await tester.pumpAndSettle();

      final fieldFinder = find.byType(TextFormField);
      await tester.enterText(fieldFinder, '0' * 64);
      await tester.tap(find.text('Run HMAC-SHA256 Verification'));
      await tester.pumpAndSettle();

      expect(
        find.text('Verification Failed (Tamper Detected)'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Renders cleanly in Crisp Academic Light Mode', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          themeMode: ThemeMode.light,
          child: const CertificateGeneratorView(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Verified PDF Certificate Studio'), findsOneWidget);
      expect(find.byType(QrCodeWidget), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Zero RenderFlex overflow on 800x360 landscape viewport', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        createTestWidget(child: const CertificateGeneratorView()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Verified PDF Certificate Studio'), findsOneWidget);
      expect(find.byType(QrCodeWidget), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
