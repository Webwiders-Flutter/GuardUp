import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/features/promotions/data/models/ad_run.model.dart';
import 'package:guardup_admin/core/error/api_exception.dart';
import 'package:guardup_admin/core/providers/supabase/supabase.provider.dart';
import 'package:guardup_admin/core/services/file_storage/file_storage.dart';
import 'package:guardup_admin/core/services/file_storage/file_upload_request.model.dart';
import 'package:guardup_admin/features/promotions/data/models/promotion_request.model.dart';
import 'package:guardup_admin/features/promotions/data/repositories/promotion.repository.dart';
import 'package:guardup_admin/features/promotions/di/promotion.providers.dart';
import 'package:guardup_admin/features/users/data/models/company.model.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeRepository implements PromotionRepository {
  List<AdRun> runs = const [];
  Object? createError;
  final created = <Map<String, dynamic>>[];
  final pages = <int>[];
  final searches = <String?>[];

  @override
  Future<List<AdRun>> getUnexpiredRuns(String companyId) async => runs;

  @override
  Future<void> create(PromotionRequest request, {String? bannerUrl}) async {
    if (createError != null) throw createError!;
    created.add(request.toJson(bannerUrl: bannerUrl));
  }

  @override
  Future<({List<CompanyModel> data, int total})> getActiveCompanies({
    required int page,
    required int pageSize,
    String? search,
  }) async {
    pages.add(page);
    searches.add(search);
    return (data: [CompanyModel(id: 'c$page', userId: 'u$page')], total: 2);
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStorage implements FileStorageService {
  final uploaded = <String>[];
  final deleted = <String>[];

  @override
  Future<String> uploadSingleFile(FileUploadRequest req) async {
    uploaded.add(req.path);
    return 'https://example.com/banner.png';
  }

  @override
  Future<void> deleteFileFromUrl(String url) async => deleted.add(url);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeClient implements SupabaseClient {
  @override
  final GoTrueClient auth = _FakeAuth();

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth implements GoTrueClient {
  @override
  User? get currentUser => const User(
    id: 'admin',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-01-01',
  );

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRepository repository;
  late _FakeStorage storage;
  late ProviderContainer container;

  final request = PromotionRequest(
    companyId: 'company',
    title: ' Event security ',
    description: ' ',
    startDate: DateTime(2026, 12, 14),
    endDate: DateTime(2026, 12, 20),
  );
  final banner = XFile('banner.png', name: 'banner.png', mimeType: 'image/png');

  setUp(() {
    repository = _FakeRepository();
    storage = _FakeStorage();
    container = ProviderContainer.test(
      overrides: [
        promotionRepositoryProvider.overrideWithValue(repository),
        fileStorageServiceProvider.overrideWithValue(storage),
        supabaseClientProvider.overrideWithValue(_FakeClient()),
      ],
    );
    container.listen(promotionFormControllerProvider, (_, _) {});
  });

  Future<bool> publish() => container
      .read(promotionFormControllerProvider.notifier)
      .publish(request, banner);

  test('publishes a free ad with the banner in the admin folder', () async {
    expect(await publish(), isTrue);
    expect(storage.uploaded.single, startsWith('admin/'));
    expect(repository.created.single, {
      'company_id': 'company',
      'banner_url': 'https://example.com/banner.png',
      'title': 'Event security',
      'description': null,
      'start_date': '2026-12-14',
      'end_date': '2026-12-20',
      'amount': 0,
      'status': 'ACTIVE',
    });
  });

  test('publishes without a banner and uploads nothing', () async {
    final published = await container
        .read(promotionFormControllerProvider.notifier)
        .publish(request, null);

    expect(published, isTrue);
    expect(storage.uploaded, isEmpty);
    expect(repository.created.single['banner_url'], isNull);
  });

  test('refuses taken dates before uploading', () async {
    repository.runs = [(start: DateTime(2000), end: DateTime(2100))];

    expect(await publish(), isFalse);
    expect(storage.uploaded, isEmpty);
    expect(repository.created, isEmpty);
  });

  test('deletes the banner when the ad is not saved', () async {
    repository.createError = ApiException('nope');

    expect(await publish(), isFalse);
    expect(storage.deleted, ['https://example.com/banner.png']);
  });

  test('sends one request for quick typing and none for a next page', () async {
    final controller = container.read(promotionFormControllerProvider.notifier);
    await controller.loadCompanies();

    final first = controller.loadCompanies(search: 'a', refresh: true);
    final second = controller.loadCompanies(search: 'ac', refresh: true);
    await controller.loadCompanies(search: 'ac');
    await Future.wait([first, second]);

    expect(repository.searches, ['', 'ac']);
    expect(repository.pages, [1, 1]);
  });

  test('loads companies page by page and restarts on a new search', () async {
    final controller = container.read(promotionFormControllerProvider.notifier);

    await controller.loadCompanies();
    final two = await controller.loadCompanies();
    await controller.loadCompanies();
    await controller.loadCompanies(search: 'a');

    expect(two.items.map((c) => c.id), ['c1', 'c2']);
    expect(repository.pages, [1, 2, 1]);
  });
}
