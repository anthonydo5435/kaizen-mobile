import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_strings.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../../core/widgets/app_text_view.dart';
import '../../../../../core/widgets/fast_circular_progress.dart';
import '../../../domain/entities/compliance_certificate.dart';

class CertificateScreen extends StatelessWidget {
  const CertificateScreen({
    super.key,
    required this.title,
    required this.description,
    required this.score,
    required this.status,
    this.certificateUrl,
  }) : certificateFuture = null;

  const CertificateScreen.loading({super.key, required this.certificateFuture})
    : title = null,
      description = null,
      score = null,
      status = null,
      certificateUrl = null;

  final String? title;
  final String? description;
  final String? score;
  final String? status;
  final String? certificateUrl;
  final Future<ComplianceCertificate>? certificateFuture;

  @override
  Widget build(BuildContext context) {
    final pendingCertificate = certificateFuture;
    if (pendingCertificate != null) {
      return FutureBuilder<ComplianceCertificate>(
        future: pendingCertificate,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _CertificateLoadingView();
          }

          final certificate = snapshot.data;
          if (snapshot.hasError || certificate == null) {
            return const _CertificateLoadFailureView();
          }

          return _CertificateContent(
            title: AppStrings.complianceCertificateTitle,
            description: certificate.trackName,
            score: certificate.displayPercentage,
            status: AppStrings.complianceCertificatePassStatus,
            certificateUrl: certificate.certificate,
          );
        },
      );
    }

    return _CertificateContent(
      title: title ?? AppStrings.complianceCertificateTitle,
      description: description ?? '',
      score: score ?? '',
      status: status ?? AppStrings.complianceCertificatePassStatus,
      certificateUrl: certificateUrl,
    );
  }
}

class _CertificateContent extends StatelessWidget {
  const _CertificateContent({
    required this.title,
    required this.description,
    required this.score,
    required this.status,
    this.certificateUrl,
  });

  final String title;
  final String description;
  final String score;
  final String status;
  final String? certificateUrl;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.mainBg,
      body: SafeArea(
        top: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 32, 8, 24),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 30),
                      _CertificateImage(certificateUrl: certificateUrl),
                      const SizedBox(height: 80),
                      _buildScoreSection(),
                      const SizedBox(height: 20),
                      _buildStatistics(),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AppButton(
                text: AppStrings.backToModules,
                backgroundColor: AppColors.purple1,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScoreSection() {
    return Column(
      children: [
        AppTextView.title1(
          score,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w500,
          fontSize: 48,
        ),
        AppTextView.title1(
          title,
          color: AppColors.secondaryColor,
          fontWeight: FontWeight.w500,
          fontSize: 24,
          textAlign: TextAlign.center,
        ),
        SizedBox(height: 8),
        AppTextView.body(
          description,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w500,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildStatistics() {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 24,
      runSpacing: 8,
      children: [
        _statistic(AppStrings.complianceQuizScoreLabel, score),
        _statistic(AppStrings.complianceQuizStatusLabel, status),
      ],
    );
  }

  Widget _statistic(String label, String value) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: label,
            style: const TextStyle(color: AppColors.grey1),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(color: AppColors.textPrimary),
          ),
        ],
      ),
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
    );
  }
}

class _CertificateLoadingView extends StatelessWidget {
  const _CertificateLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.mainBg,
      body: SafeArea(child: Center(child: FastCircularProgressIndicator())),
    );
  }
}

class _CertificateLoadFailureView extends StatelessWidget {
  const _CertificateLoadFailureView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.mainBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const AppTextView.body(
                AppStrings.complianceCertificateLoadFailedDescription,
                color: AppColors.textSecondary,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              AppButton(
                text: AppStrings.backToModules,
                backgroundColor: AppColors.lightPurple1,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CertificateImage extends StatelessWidget {
  const _CertificateImage({required this.certificateUrl});

  final String? certificateUrl;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = certificateUrl?.trim();
    if (resolvedUrl == null || resolvedUrl.isEmpty) {
      return Image.asset(
        'lib/assets/images/certificate.png',
        width: 350,
        height: 250,
        fit: BoxFit.contain,
      );
    }

    return CachedNetworkImage(
      imageUrl: resolvedUrl,
      width: 350,
      height: 250,
      fit: BoxFit.contain,
      placeholder: (_, __) => Image.asset(
        'lib/assets/images/no_image.png',
        width: 350,
        height: 250,
        fit: BoxFit.contain,
      ),
      errorWidget: (_, __, ___) => Image.asset(
        'lib/assets/images/no_image.png',
        width: 350,
        height: 250,
        fit: BoxFit.contain,
      ),
    );
  }
}
