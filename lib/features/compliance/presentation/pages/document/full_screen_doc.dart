// ignore_for_file: file_names

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:sparrowkaizen/core/constants/app_colors.dart';
import 'package:sparrowkaizen/core/utils/custom_functions.dart';
import 'package:sparrowkaizen/core/widgets/fast_circular_progress.dart';

import '../../../../../core/constants/app_strings.dart';
import '../../document_center_strings.dart';

class ViewFullScreenDoc extends StatelessWidget {
  const ViewFullScreenDoc({
    super.key,
    required this.title,
    required this.imageUrl,
  });

  final String title;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.mainBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 2, 12),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    child: SvgPicture.asset(
                      '${AppStrings.imagePath}back.svg',
                      width: 22,
                      height: 22,
                      colorFilter: const ColorFilter.mode(
                        Colors.white,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: DocumentFilePreview(url: imageUrl, fileName: title),
            ),
          ],
        ),
      ),
    );
  }
}

class DocumentFilePreview extends StatelessWidget {
  const DocumentFilePreview({
    super.key,
    required this.url,
    required this.fileName,
    this.fitPdfWidth = false,
  });

  static const _loading = Center(child: FastCircularProgressIndicator());
  static const _fitWidthSizing = PdfViewerSizeDelegateProviderSmart(
    smartMaxScale: double.infinity,
  );

  final String url;
  final String fileName;
  final bool fitPdfWidth;

  bool _isPdfFile(Uri uri) {
    final path = uri.path.toLowerCase();
    final isImage = const ['.png', '.jpeg', '.jpg'].any(path.endsWith);
    return path.endsWith('.pdf') ||
        (!isImage && fileName.trim().toLowerCase().endsWith('.pdf'));
  }

  @override
  Widget build(BuildContext context) {
    final resolved = CustomFunctions.resolveNetworkUrl(url);
    final uri = resolved == null ? null : Uri.tryParse(resolved);
    if (uri == null) return const _DocumentPreviewError();
    if (_isPdfFile(uri)) {
      return _buildPdfPreview(uri);
    }

    final image = InteractiveViewer(
      minScale: 1,
      maxScale: 4,
      child: CachedNetworkImage(
        imageUrl: uri.toString(),
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
        placeholder: (_, _) => _loading,
        errorWidget: (_, _, _) => const _DocumentPreviewError(),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: SizedBox.expand(child: image),
    );
  }

  Widget _buildPdfPreview(Uri uri) {
    final reference = PdfDocumentRefUri(
      uri,
      useProgressiveLoading: true,
      preferRangeAccess: true,
    );
    return ColoredBox(
      color: AppColors.mainBg,
      child: PdfViewer(
        reference,
        params: PdfViewerParams(
          margin: 0,
          backgroundColor: AppColors.mainBg,
          pageDropShadow: const BoxShadow(color: Colors.transparent),
          sizeDelegateProvider: fitPdfWidth ? _fitWidthSizing : null,
          loadingBannerBuilder: (_, _, _) => _loading,
          errorBannerBuilder: (_, _, _, _) => const _DocumentPreviewError(),
        ),
      ),
    );
  }
}

class _DocumentPreviewError extends StatelessWidget {
  const _DocumentPreviewError();

  @override
  Widget build(BuildContext context) => const Center(
    heightFactor: 1,
    child: Padding(
      padding: EdgeInsets.all(8),
      child: Text(
        DocumentCenterStrings.previewUnavailable,
        style: TextStyle(color: AppColors.textSecondary),
        textAlign: TextAlign.center,
      ),
    ),
  );
}
