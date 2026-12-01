import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/datasources/compliance_remote_data_source.dart';
import '../../data/repositories/compliance_document_media_repository_impl.dart';
import '../../data/repositories/compliance_repository_impl.dart';
import '../../domain/entities/compliance_tab_type.dart';
import '../../domain/repositories/compliance_document_media_repository.dart';
import '../../domain/usecases/get_compliance_overview_usecase.dart';
import '../../domain/usecases/pick_compliance_document_file_usecase.dart';
import '../../domain/usecases/upload_compliance_document_usecase.dart';
import '../compliance_interaction_theme.dart';
import '../providers/compliance_controller.dart';
import 'document/document_center_tabs.dart';
import 'learning_track_browse_screen.dart';

class ComplianceScreen extends StatelessWidget {
  const ComplianceScreen({super.key, required this.module});

  final ComplianceTabType module;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ComplianceDocumentMediaRepository>(
          create: (_) => ComplianceDocumentMediaRepositoryImpl(),
        ),
        ProxyProvider<
          ComplianceDocumentMediaRepository,
          PickComplianceDocumentFileUseCase
        >(
          update: (_, repository, __) =>
              PickComplianceDocumentFileUseCase(repository),
        ),
        Provider<ComplianceRemoteDataSource>(
          create: (_) => createComplianceRemoteDataSource(),
        ),
        ProxyProvider<ComplianceRemoteDataSource, ComplianceRepositoryImpl>(
          update: (_, remoteDataSource, __) =>
              createComplianceRepository(remoteDataSource),
        ),
        ProxyProvider<ComplianceRepositoryImpl, GetComplianceOverviewUseCase>(
          update: (_, repository, __) =>
              createGetComplianceOverviewUseCase(repository),
        ),
        ProxyProvider<
          ComplianceRepositoryImpl,
          UploadComplianceDocumentUseCase
        >(
          update: (_, repository, __) =>
              UploadComplianceDocumentUseCase(repository),
        ),
      ],
      child: ComplianceInteractionTheme(
        child: module == ComplianceTabType.learningTrack
            ? const LearningTrackBrowseScreen()
            : const DocumentCenterTabs(),
      ),
    );
  }
}
