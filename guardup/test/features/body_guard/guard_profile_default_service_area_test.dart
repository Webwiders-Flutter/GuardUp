import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:guardup/core/services/file_storage/file_storage.service.dart';
import 'package:guardup/core/services/geocoding/current_place.service.dart';
import 'package:guardup/features/auth/data/models/user.model.dart';
import 'package:guardup/features/auth/data/models/user_account_request.model.dart';
import 'package:guardup/features/auth/data/repositories/user.repository.dart';
import 'package:guardup/features/body_guard/bloc/guard_profile/guard_profile_bloc.dart';
import 'package:guardup/features/body_guard/data/models/body_guard.model.dart';
import 'package:guardup/features/body_guard/data/models/bodyguard_profile_request.model.dart';
import 'package:guardup/features/body_guard/data/repositories/availability.repository.dart';
import 'package:guardup/features/body_guard/data/repositories/bodyguard.repository.dart';
import 'package:guardup/features/services/data/repositories/services.repository.dart';
import 'package:guardup/shared/models/geo_point.model.dart';
import 'package:guardup/shared/models/record_owner.model.dart';

class _MockBodyguardRepository extends Mock implements BodyguardRepository {}

class _MockUserRepository extends Mock implements UserRepository {}

class _MockServicesRepository extends Mock implements ServicesRepository {}

class _MockAvailabilityRepository extends Mock
    implements AvailabilityRepository {}

class _MockFileStorageService extends Mock implements FileStorageService {}

class _MockCurrentPlaceService extends Mock implements CurrentPlaceService {}

const _request = BodyguardProfileRequest(
  name: 'Alex',
  hourlyRate: 50,
  bio: 'Bio',
);

const _here = GeoPlace(
  label: '1 Main St, Springfield',
  point: GeoPoint(40.1, -74.2),
);

void main() {
  late _MockBodyguardRepository bodyguardRepository;
  late _MockUserRepository userRepository;
  late _MockServicesRepository servicesRepository;
  late _MockCurrentPlaceService currentPlace;

  setUpAll(() {
    registerFallbackValue(const AccountOwner('u1'));
    registerFallbackValue(_request);
    registerFallbackValue(const UserAccountRequest(name: 'Alex'));
  });

  setUp(() {
    bodyguardRepository = _MockBodyguardRepository();
    userRepository = _MockUserRepository();
    servicesRepository = _MockServicesRepository();
    currentPlace = _MockCurrentPlaceService();

    when(() => bodyguardRepository.upsertForAccount(any(), any()))
        .thenAnswer((_) async {});
    when(() => userRepository.updateAccount(any(), any()))
        .thenAnswer((_) async => const UserModel(id: 'user-1', name: 'Alex'));
    when(() => servicesRepository.assign(any(), any()))
        .thenAnswer((_) async {});
  });

  GuardProfileBloc buildBloc({BodyGuardModel? preview}) => GuardProfileBloc(
    bodyguardRepository: bodyguardRepository,
    userRepository: userRepository,
    servicesRepository: servicesRepository,
    availabilityRepository: _MockAvailabilityRepository(),
    fileStorageService: _MockFileStorageService(),
    currentPlaceService: currentPlace,
    owner: const AccountOwner('user-1'),
    preview: preview,
    getCurrentUserId: () => 'user-1',
  );

  Future<BodyguardProfileRequest> submitAndCapture(
    GuardProfileBloc bloc,
  ) async {
    bloc.add(const GuardProfileSubmitted(_request));
    await expectLater(
      bloc.stream,
      emitsThrough(
        predicate<GuardProfileState>((s) => s.submitStatus.isSuccess),
      ),
    );
    await bloc.close();
    return verify(
          () => bodyguardRepository.upsertForAccount('user-1', captureAny()),
        ).captured.single
        as BodyguardProfileRequest;
  }

  group('GuardProfileBloc default service area', () {
    test('a new guard gets the current place as service area', () async {
      when(() => currentPlace.resolve()).thenAnswer((_) async => _here);

      final saved = await submitAndCapture(buildBloc());

      expect(saved.address, _here.label);
      expect(saved.latitude, 40.1);
      expect(saved.longitude, -74.2);
      expect(saved.name, 'Alex');
      expect(saved.hourlyRate, 50);
    });

    test('a guard that already has a service area keeps it', () async {
      final saved = await submitAndCapture(
        buildBloc(
          preview: const BodyGuardModel(id: 'bg-1', address: 'Old address'),
        ),
      );

      verifyNever(() => currentPlace.resolve());
      expect(saved.address, isNull);
      expect(saved.latitude, isNull);
    });

    test('registration still succeeds when no location is found', () async {
      when(() => currentPlace.resolve()).thenAnswer((_) async => null);

      final saved = await submitAndCapture(buildBloc());

      expect(saved.address, isNull);
      expect(saved.latitude, isNull);
    });

    test('a new company guard gets the company service area', () async {
      when(() => bodyguardRepository.getMyCompanyId(any()))
          .thenAnswer((_) async => 'co-1');
      when(() => bodyguardRepository.getCompanyArea('co-1'))
          .thenAnswer((_) async => _here);
      when(
        () => bodyguardRepository.saveManaged(
          id: any(named: 'id'),
          companyId: any(named: 'companyId'),
          request: any(named: 'request'),
        ),
      ).thenAnswer((_) async => const BodyGuardModel(id: 'bg-2'));

      final bloc = GuardProfileBloc(
        bodyguardRepository: bodyguardRepository,
        userRepository: userRepository,
        servicesRepository: servicesRepository,
        availabilityRepository: _MockAvailabilityRepository(),
        fileStorageService: _MockFileStorageService(),
        currentPlaceService: currentPlace,
        owner: const ManagedBodyguardOwner(''),
        getCurrentUserId: () => 'company-user',
      );
      bloc.add(const GuardProfileSubmitted(_request));
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<GuardProfileState>((s) => s.submitStatus.isSuccess),
        ),
      );
      await bloc.close();

      final saved =
          verify(
                () => bodyguardRepository.saveManaged(
                  id: any(named: 'id'),
                  companyId: 'co-1',
                  request: captureAny(named: 'request'),
                ),
              ).captured.single
              as BodyguardProfileRequest;
      expect(saved.address, _here.label);
      expect(saved.latitude, 40.1);
      verifyNever(() => currentPlace.resolve());
    });
  });
}
