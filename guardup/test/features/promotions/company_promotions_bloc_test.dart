import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/features/promotions/data/models/ad_run.model.dart';
import 'package:guardup/core/constants/api/json_keys.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/extensions/promotion.extension.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/core/services/file_storage/file_storage.service.dart';
import 'package:guardup/core/services/file_storage/models/file_upload_request.model.dart';
import 'package:guardup/features/payments/data/models/payment_request.model.dart';
import 'package:guardup/features/payments/data/models/payment_result.model.dart';
import 'package:guardup/features/payments/data/services/payment.service.dart';
import 'package:guardup/features/promotions/promotions.dart';
import 'package:guardup/shared/bloc/pagination/pagination.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';

class MockPromotionRepository extends Mock implements PromotionRepository {}

class MockFileStorageService extends Mock implements FileStorageService {}

class MockPaymentService extends Mock implements PaymentService {}

class FakeRequest extends Fake implements PromotionRequest {}

class FakeUpload extends Fake implements FileUploadRequest {}

PromotionModel _promotion({PromotionStatus status = PromotionStatus.active}) =>
    PromotionModel(
      id: 'p1',
      companyId: 'c1',
      bannerUrl: 'old-url',
      title: 'Ad',
      startDate: DateTime(2026, 12, 7),
      endDate: DateTime(2026, 12, 13),
      status: status,
    );

void main() {
  late MockPromotionRepository repository;
  late MockFileStorageService storage;

  setUpAll(() {
    registerFallbackValue(FakeRequest());
    registerFallbackValue(const RegistrationPayment());
    registerFallbackValue(FakeUpload());
    registerFallbackValue(PromotionStatus.active);
    registerFallbackValue(const PromotionFilters());
  });

  setUp(() {
    repository = MockPromotionRepository();
    storage = MockFileStorageService();
    when(() => storage.uploadSingleFile(any()))
        .thenAnswer((_) async => 'new-url');
    when(() => storage.deleteFileFromUrl(any())).thenAnswer((_) async {});
    when(() => repository.isBannerInUse(any())).thenAnswer((_) async => false);
  });

  group('PromotionsBloc', () {
    blocTest<PromotionsBloc, PromotionsState>(
      'switches an active ad off and keeps it updated in the Current tab',
      build: () {
        when(
          () => repository.getPaginated(
            page: any(named: 'page'),
            pageSize: any(named: 'pageSize'),
            filters: any(named: 'filters'),
            search: any(named: 'search'),
          ),
        ).thenAnswer((_) async => (data: [_promotion()], total: 1));
        when(
          () => repository.setStatus(any(), any()),
        ).thenAnswer((_) async => _promotion(status: PromotionStatus.deactive));
        return PromotionsBloc(repository, companyId: 'c1');
      },
      act: (bloc) async {
        bloc.add(const PaginationLoadRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(PromotionActiveToggled(_promotion()));
      },
      verify: (bloc) {
        expect(bloc.state.filters.companyId, 'c1');
        expect(bloc.state.pagination.items, hasLength(1));
        expect(
          bloc.state.pagination.items.first.status,
          PromotionStatus.deactive,
        );
        verify(() => repository.setStatus('p1', PromotionStatus.deactive))
            .called(1);
      },
    );

    blocTest<PromotionsBloc, PromotionsState>(
      'a new tab loads with that tab filter',
      build: () {
        when(
          () => repository.getPaginated(
            page: any(named: 'page'),
            pageSize: any(named: 'pageSize'),
            filters: any(named: 'filters'),
            search: any(named: 'search'),
          ),
        ).thenAnswer((_) async => (data: <PromotionModel>[], total: 0));
        return PromotionsBloc(repository, companyId: 'c1');
      },
      act: (bloc) => bloc.add(const PromotionsTabChanged(PromotionTab.expired)),
      verify: (_) => verify(
        () => repository.getPaginated(
          page: 1,
          pageSize: any(named: 'pageSize'),
          filters: const PromotionFilters(
            companyId: 'c1',
            tab: PromotionTab.expired,
          ),
        ),
      ).called(1),
    );

    blocTest<PromotionsBloc, PromotionsState>(
      'never touches a blocked ad',
      build: () => PromotionsBloc(repository, companyId: 'c1'),
      act: (bloc) => bloc.add(
        PromotionActiveToggled(_promotion(status: PromotionStatus.blocked)),
      ),
      expect: () => <PromotionsState>[],
    );
  });

  group('BookedAdDatesCubit', () {
    final run = (start: DateTime(2026, 12, 20), end: DateTime(2026, 12, 22));

    blocTest<BookedAdDatesCubit, ApiState<List<AdRun>>>(
      'loads the days the company has taken',
      build: () {
        when(() => repository.getUnexpiredRuns('c1'))
            .thenAnswer((_) async => [run]);
        return BookedAdDatesCubit(repository, companyId: 'c1');
      },
      act: (cubit) => cubit.load(),
      verify: (cubit) => expect(cubit.state.dataOrNull, [run]),
    );

    blocTest<BookedAdDatesCubit, ApiState<List<AdRun>>>(
      'a failed load gives no dates',
      build: () {
        when(() => repository.getUnexpiredRuns('c1'))
            .thenThrow(ApiException('nope'));
        return BookedAdDatesCubit(repository, companyId: 'c1');
      },
      act: (cubit) => cubit.load(),
      verify: (cubit) => expect(cubit.state.isFailure, isTrue),
    );
  });

  group('PromotionFormBloc', () {
    PromotionFormBloc build({
      PromotionModel? promotion,
      PromotionModel? repostOf,
      double adFee = 0,
      PaymentService? paymentService,
    }) => PromotionFormBloc(
      repository: repository,
      fileStorageService: storage,
      paymentService: paymentService ?? MockPaymentService(),
      companyId: 'c1',
      getCurrentUserId: () => 'u1',
      getAdFee: () => adFee,
      promotion: promotion,
      repostOf: repostOf,
      pollInterval: Duration.zero,
    );

    void stubSave() =>
        when(() => repository.createOrUpdate(any(), id: any(named: 'id')))
            .thenAnswer((_) async => _promotion());

    void pickAndSubmit(PromotionFormBloc bloc) {
      bloc.add(PromotionFormImagePicked(XFile('banner.png')));
      bloc.add(const PromotionFormSubmitted(title: 'Ad'));
    }

    PromotionRequest sentRequest() =>
        verify(
              () =>
                  repository.createOrUpdate(captureAny(), id: any(named: 'id')),
            ).captured.single
            as PromotionRequest;

    blocTest<PromotionFormBloc, PromotionFormState>(
      'a new ad sends both run dates',
      build: () {
        stubSave();
        return build();
      },
      act: (bloc) => bloc.add(
        PromotionFormSubmitted(
          title: 'Ad',
          startDate: DateTime(2026, 12, 20),
          endDate: DateTime(2026, 12, 22),
        ),
      ),
      verify: (_) {
        final json = sentRequest().toJson();
        expect(json[JsonKeys.startDate], '2026-12-20');
        expect(json[JsonKeys.endDate], '2026-12-22');
      },
    );

    blocTest<PromotionFormBloc, PromotionFormState>(
      'creates an ad without a banner and uploads nothing',
      build: () {
        stubSave();
        return build();
      },
      act: (bloc) => bloc.add(const PromotionFormSubmitted(title: 'Ad')),
      verify: (_) {
        expect(sentRequest().bannerUrl, isNull);
        verifyZeroInteractions(storage);
      },
    );

    blocTest<PromotionFormBloc, PromotionFormState>(
      'a removed banner is saved as none',
      build: () {
        stubSave();
        when(() => repository.isBannerInUse(any()))
            .thenAnswer((_) async => true);
        return build(promotion: _promotion());
      },
      act: (bloc) => bloc
        ..add(const PromotionFormImageRemoved())
        ..add(const PromotionFormSubmitted(title: 'Ad')),
      verify: (_) => expect(sentRequest().bannerUrl, isNull),
    );

    blocTest<PromotionFormBloc, PromotionFormState>(
      'uploads the banner, then creates the ad for the company',
      build: () {
        stubSave();
        return build();
      },
      act: pickAndSubmit,
      verify: (bloc) {
        expect(bloc.state.submitStatus.isSuccess, isTrue);
        final request = sentRequest();
        expect(request.bannerUrl, 'new-url');
        expect(request.companyId, 'c1');
        verifyNever(() => storage.deleteFileFromUrl(any()));
      },
    );

    blocTest<PromotionFormBloc, PromotionFormState>(
      'an edit with a new image deletes the old one',
      build: () {
        stubSave();
        return build(promotion: _promotion());
      },
      act: pickAndSubmit,
      verify: (_) {
        expect(sentRequest().companyId, isNull);
        verify(() => storage.deleteFileFromUrl('old-url')).called(1);
      },
    );

    blocTest<PromotionFormBloc, PromotionFormState>(
      'a repost creates a new ad with the old banner',
      build: () {
        stubSave();
        return build(repostOf: _promotion());
      },
      act: (bloc) => bloc.add(const PromotionFormSubmitted(title: 'Ad')),
      verify: (_) {
        final request = sentRequest();
        expect(request.companyId, 'c1');
        expect(request.bannerUrl, 'old-url');
        verifyNever(() => storage.uploadSingleFile(any()));
        verifyNever(() => storage.deleteFileFromUrl(any()));
      },
    );

    blocTest<PromotionFormBloc, PromotionFormState>(
      'keeps a replaced banner that another ad still uses',
      build: () {
        stubSave();
        when(() => repository.isBannerInUse('old-url'))
            .thenAnswer((_) async => true);
        return build(promotion: _promotion());
      },
      act: pickAndSubmit,
      verify: (_) => verifyNever(() => storage.deleteFileFromUrl(any())),
    );

    blocTest<PromotionFormBloc, PromotionFormState>(
      'removes the uploaded image when saving fails',
      build: () {
        when(() => repository.createOrUpdate(any(), id: any(named: 'id')))
            .thenThrow(ApiException('nope'));
        return build();
      },
      act: pickAndSubmit,
      verify: (bloc) {
        expect(bloc.state.submitStatus.isFailure, isTrue);
        verify(() => storage.deleteFileFromUrl('new-url')).called(1);
      },
    );
  });

  group('PromotionFormBloc with a fee', () {
    late MockPaymentService payments;

    PromotionFormBloc build(PaymentResult result) {
      payments = MockPaymentService();
      when(() => payments.pay(any())).thenAnswer((_) async => result);
      return PromotionFormBloc(
        repository: repository,
        fileStorageService: storage,
        paymentService: payments,
        companyId: 'c1',
        getCurrentUserId: () => 'u1',
        getAdFee: () => 10,
        pollInterval: Duration.zero,
      );
    }

    void pickAndSubmit(PromotionFormBloc bloc) => bloc
      ..add(PromotionFormImagePicked(XFile('banner.png')))
      ..add(
        PromotionFormSubmitted(
          title: 'Ad',
          startDate: DateTime(2026, 12, 20),
          endDate: DateTime(2026, 12, 22),
        ),
      );

    blocTest<PromotionFormBloc, PromotionFormState>(
      'pays with the whole ad and waits until the server published it',
      build: () {
        var looks = 0;
        when(() => repository.findById('p1'))
            .thenAnswer((_) async => ++looks == 2 ? _promotion() : null);
        return build(const PaymentResult.paid(promotionId: 'p1'));
      },
      act: pickAndSubmit,
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        final paid =
            verify(() => payments.pay(captureAny())).captured.single
                as PromotionPayment;
        expect(paid.promotion.toJson(), {
          JsonKeys.title: 'Ad',
          JsonKeys.bannerUrl: 'new-url',
          JsonKeys.description: null,
          JsonKeys.companyId: 'c1',
          JsonKeys.startDate: '2026-12-20',
          JsonKeys.endDate: '2026-12-22',
        });
        expect(bloc.state.submitStatus.dataOrNull?.id, 'p1');
        verifyNever(
          () => repository.createOrUpdate(any(), id: any(named: 'id')),
        );
      },
    );

    blocTest<PromotionFormBloc, PromotionFormState>(
      'a paid ad that is not published yet is a success and keeps its banner',
      build: () {
        when(() => repository.findById('p1')).thenAnswer((_) async => null);
        return build(const PaymentResult.paid(promotionId: 'p1'));
      },
      act: pickAndSubmit,
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        expect(bloc.state.submitStatus.isSuccess, isTrue);
        expect(bloc.state.submitStatus.dataOrNull, isNull);
        verifyNever(() => storage.deleteFileFromUrl(any()));
      },
    );

    blocTest<PromotionFormBloc, PromotionFormState>(
      'a closed checkout removes the uploaded banner and creates nothing',
      build: () => build(const PaymentResult.cancelled()),
      act: pickAndSubmit,
      verify: (bloc) {
        expect(
          bloc.state.submitStatus,
          const ApiState<PromotionModel?>.initial(),
        );
        verify(() => storage.deleteFileFromUrl('new-url')).called(1);
        verifyNever(() => repository.findById(any()));
        verifyNever(
          () => repository.createOrUpdate(any(), id: any(named: 'id')),
        );
      },
    );
  });

  test('the phase follows status and inclusive run dates', () {
    final ad = _promotion();

    expect(ad.phaseOn(DateTime(2026, 12, 6)), PromotionPhase.scheduled);
    expect(ad.phaseOn(DateTime(2026, 12, 13, 23)), PromotionPhase.live);
    expect(ad.phaseOn(DateTime(2026, 12, 14)), PromotionPhase.expired);
  });
}
