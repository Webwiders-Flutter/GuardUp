// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appNameSplash => 'Starter';

  @override
  String get tagline => 'Your journey starts here';

  @override
  String get loginTitle => 'Login';

  @override
  String get signUpTitle => 'Sign Up';

  @override
  String get dontHaveAccountText => 'If you don\'t have any account';

  @override
  String get haveAccountText => 'If you have any account';

  @override
  String get signup => 'Signup';

  @override
  String get login => 'Login';

  @override
  String get emailLabel => 'Email';

  @override
  String get emailHint => 'Email';

  @override
  String get passwordLabel => 'Password';

  @override
  String get passwordHint => 'Password';

  @override
  String get completeProfileTitle => 'Complete Profile';

  @override
  String get fullNameLabel => 'Full Name';

  @override
  String get fullNameHint => 'Enter your full name';

  @override
  String get fullNameRequired => 'Name is required';

  @override
  String get bioLabel => 'Bio';

  @override
  String get bioHint => 'Tell us about yourself';

  @override
  String get dobLabel => 'Date of Birth';

  @override
  String get dobHint => 'Select your date of birth';

  @override
  String get dobRequired => 'Date of birth is required';

  @override
  String get genderLabel => 'Gender';

  @override
  String get genderMale => 'Male';

  @override
  String get genderFemale => 'Female';

  @override
  String get genderOther => 'Other';

  @override
  String get genderUnknown => 'Unknown';

  @override
  String get emailAddressHint => 'Your email address';

  @override
  String get fillRequiredFieldsError => 'Please fill all required fields';

  @override
  String get selectGenderError => 'Please select a gender';

  @override
  String get selectProfileImageError => 'Please select a profile image';

  @override
  String get checkYourEmail => 'Check Your Email';

  @override
  String get sentVerificationLink => 'We\'ve sent a verification link to';

  @override
  String get checkInboxInstructions =>
      'Please check your inbox and tap the verification link to continue.';

  @override
  String get resendEmail => 'Resend Email';

  @override
  String resendEmailWithSeconds(int seconds) {
    return 'Resend Email (${seconds}s)';
  }

  @override
  String get continueBtn => 'Continue';

  @override
  String get wrongEmailText => 'Wrong email? ';

  @override
  String get goBack => 'Go Back';

  @override
  String get failedToLoadMore => 'Failed to load more';

  @override
  String get somethingWentWrong => 'Something went wrong';

  @override
  String get noDataFound => 'No data found';

  @override
  String fieldRequired(String fieldName) {
    return '$fieldName is required';
  }

  @override
  String get thisField => 'This field';

  @override
  String get emailRequired => 'Email is required';

  @override
  String get enterValidEmail => 'Enter a valid email';

  @override
  String get passwordRequired => 'Password is required';

  @override
  String passwordMinLengthError(int minLength) {
    return 'Password must be at least $minLength characters';
  }

  @override
  String get strongPasswordError =>
      'Password must include upper, lower, number & special char';

  @override
  String get phoneRequired => 'Phone number is required';

  @override
  String get enterValidPhone => 'Enter valid 10-digit phone number';

  @override
  String minLengthError(int length) {
    return 'Minimum $length characters required';
  }

  @override
  String maxLengthError(int length) {
    return 'Maximum $length characters allowed';
  }

  @override
  String get thisFieldRequired => 'This field is required';

  @override
  String get enterValidNumber => 'Enter a valid number';

  @override
  String get pleaseConfirmPassword => 'Please confirm password';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get exitApp => 'Exit App';

  @override
  String get areYouSureYouWantToLeaveAnyUnsavedChangesWillBeLost =>
      'Are you sure you want to leave? Any unsaved changes will be lost.';

  @override
  String get exit => 'Exit';

  @override
  String get thisItem => 'this item';

  @override
  String get thisActionCannotBeUndoneAreYouAbsolutelySure =>
      'This action cannot be undone. Are you absolutely sure?';

  @override
  String get keep => 'Keep';

  @override
  String get delete => 'Delete';

  @override
  String deleteItem(String itemName) {
    return 'Delete $itemName';
  }

  @override
  String get great => 'Great!';

  @override
  String get proceed => 'Proceed';

  @override
  String get gotIt => 'Got it';

  @override
  String get logOut => 'Log Out';

  @override
  String get youWillBeSignedOutOfYourAccount =>
      'You will be signed out of your account.';

  @override
  String get selectAVideo => 'Select a video';

  @override
  String get selectAnImage => 'Select an image';

  @override
  String get chooseFromYourVideoLibraryOrTakeAVideo =>
      'Choose from your video library or take a video';

  @override
  String get chooseFromYourGalleryOrTakeAPhoto =>
      'Choose from your gallery or take a photo';

  @override
  String get searchItem => 'Search item';

  @override
  String get chooseFromGallery => 'Choose from Gallery';

  @override
  String get selectFromYourVideoLibrary => 'Select from your video library';

  @override
  String get selectFromYourPhotoLibrary => 'Select from your photo library';

  @override
  String get takeAPhoto => 'Take a Photo';

  @override
  String get useCameraToCaptureNewImage => 'Use camera to capture new image';

  @override
  String get invalidImageSourceConfiguration =>
      'Invalid image source configuration';

  @override
  String get withoutContextMessages => 'withoutContextMessages';

  @override
  String get connectionTimeout => 'Connection timeout';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String get requestCancelled => 'Request cancelled';

  @override
  String get noInternetConnection => 'No internet connection';

  @override
  String get serverError => 'Server error';

  @override
  String get failedToParseResponse => 'Failed to parse response';

  @override
  String get noFilesProvided => 'No files provided';

  @override
  String get requestFailed => 'Request failed';

  @override
  String get unexpectedError => 'Unexpected error';

  @override
  String get invalidEmailOrPassword => 'Invalid email or password';

  @override
  String get userNotFound => 'User not found';

  @override
  String get emailAlreadyInUse => 'Email already in use';

  @override
  String get weakPassword => 'Weak password';

  @override
  String get tooManyRequestsTryAgainLater =>
      'Too many requests. Try again later.';

  @override
  String get userAccountDisabled => 'User account disabled';

  @override
  String get documentNotFound => 'Document not found';

  @override
  String get authenticationFailed => 'Authentication failed';

  @override
  String get serviceUnavailable => 'Service unavailable';

  @override
  String get databaseError => 'Database error';

  @override
  String get requestTimeout => 'Request timeout';

  @override
  String get invalidDataFormat => 'Invalid data format';

  @override
  String get permissionDenied => 'Permission denied';

  @override
  String get userIsNotLoggedIn => 'User is not logged in';

  @override
  String get failedToUpdateProfilePleaseTryAgainLater =>
      'Failed to update profile. Please try again later.';

  @override
  String get failedToDeleteProfilePleaseTryAgainLater =>
      'Failed to delete profile. Please try again later.';

  @override
  String get emailIsRequired => 'Email is required';

  @override
  String get failedToResetPasswordPleaseTryAgainLater =>
      'Failed to reset password. Please try again later.';

  @override
  String get passwordIsRequired => 'Password is required';

  @override
  String get failedToLoginPleaseTryAgainLater =>
      'Failed to login. Please try again later.';

  @override
  String get failedToLogoutPleaseTryAgainLater =>
      'Failed to logout. Please try again later.';

  @override
  String get failedToGetUserProfilePleaseTryAgainLater =>
      'Failed to get user profile. Please try again later.';

  @override
  String get failedToSendVerificationEmailPleaseTryAgainLater =>
      'Failed to send verification email. Please try again later.';

  @override
  String get failedToSignupPleaseTryAgainLater =>
      'Failed to signup. Please try again later.';

  @override
  String get failedToListenAuthStateChanges =>
      'Failed to listen auth state changes';

  @override
  String get signupFailed => 'Signup failed';

  @override
  String get loginFailed => 'Login failed';

  @override
  String get verificationEmailSent => 'Verification email sent';

  @override
  String get failedToSendVerificationEmail =>
      'Failed to send verification email';

  @override
  String get failedToRefreshCurrentUser => 'Failed to refresh current user';

  @override
  String get failedToLogout => 'Failed to logout';

  @override
  String get pleaseVerifyYourEmailFirst => 'Please verify your email first';

  @override
  String get profileCompletedSuccessfully => 'Profile completed successfully';

  @override
  String get failedToCompleteProfile => 'Failed to complete profile';

  @override
  String get imagePickerFailed => 'Image picker failed';

  @override
  String get videoPickerFailed => 'Video picker failed';

  @override
  String get cropImage => 'Crop Image';

  @override
  String get done => 'Done';

  @override
  String get pleaseTryAgain => 'Please try again';

  @override
  String get provideEitherIconOrLottieAssetNotBoth =>
      'Provide either icon or lottieAsset, not both.';

  @override
  String get tryRefreshingOrCheckBackLater =>
      'Try refreshing or check back later';

  @override
  String get retry => 'Retry';

  @override
  String get refresh => 'Refresh';

  @override
  String get permissionLocationName => 'Location';

  @override
  String get permissionCameraName => 'Camera';

  @override
  String get permissionPhotosName => 'Photos';

  @override
  String get permissionMicrophoneName => 'Microphone';

  @override
  String get permissionNotificationName => 'Notifications';

  @override
  String get permissionBluetoothName => 'Bluetooth';

  @override
  String get permissionContactsName => 'Contacts';

  @override
  String get permissionCalendarName => 'Calendar';

  @override
  String get permissionRemindersName => 'Reminders';

  @override
  String get permissionStorageName => 'Storage';

  @override
  String enablePermissionAccess(String permission) {
    return 'Enable $permission Access';
  }

  @override
  String defaultPermissionExplanation(String permission) {
    return 'We need access to your $permission to provide full functionality. Rest assured, your data is kept secure.';
  }

  @override
  String get grantPermission => 'Grant Permission';

  @override
  String get notNow => 'Not Now';

  @override
  String serviceIsOff(String service) {
    return '$service is Off';
  }

  @override
  String serviceOffExplanation(String service) {
    return 'Your system $service seems to be disabled. To proceed, please toggle it on in settings.';
  }

  @override
  String get bluetoothService => 'Bluetooth';

  @override
  String get locationServices => 'Location Services';

  @override
  String get serviceDisabledBullet1 => 'Required to scan and connect devices';

  @override
  String get serviceDisabledBullet2 => 'Enables native discovery features';

  @override
  String get serviceDisabledBullet3 =>
      'Turn on directly in your phone settings panel';

  @override
  String get openSystemSettings => 'Open System Settings';

  @override
  String get goBackBtn => 'Go Back';

  @override
  String permissionAccessDisabled(String permission) {
    return '$permission Access Disabled';
  }

  @override
  String permissionDisabledExplanation(String permission) {
    return 'You have permanently disabled $permission access. Please follow these quick steps to re-enable:';
  }

  @override
  String get permanentlyDeniedBullet1 => '1. Tap \"Open Settings\" below.';

  @override
  String permanentlyDeniedBullet2(String permission) {
    return '2. Select \"Permissions\" (or \"$permission\").';
  }

  @override
  String get permanentlyDeniedBullet3 =>
      '3. Toggle the permission to \"Allowed\" or \"Always\".';

  @override
  String get openAppSettings => 'Open App Settings';

  @override
  String get bulletLocation1 => 'Find nearby locations and destinations';

  @override
  String get bulletLocation2 => 'Get highly accurate mapping features';

  @override
  String get bulletLocation3 => 'Optimize routes and navigation guidelines';

  @override
  String get bulletCamera1 => 'Take beautiful photos and video directly in-app';

  @override
  String get bulletCamera2 => 'Scan QR codes instantly';

  @override
  String get bulletCamera3 => 'Personalize your avatar dynamically';

  @override
  String get bulletPhotos1 =>
      'Select and upload existing photos from your library';

  @override
  String get bulletPhotos2 => 'Save downloaded media safely to your device';

  @override
  String get bulletPhotos3 => 'Manage album-specific selections';

  @override
  String get bulletMicrophone1 => 'Record high-quality voice audio notes';

  @override
  String get bulletMicrophone2 => 'Enable hands-free speech interactions';

  @override
  String get bulletMicrophone3 => 'Capture sound during video recordings';

  @override
  String get bulletNotification1 =>
      'Receive instant real-time alerts and updates';

  @override
  String get bulletNotification2 =>
      'Get notification of critical security events';

  @override
  String get bulletNotification3 => 'Never miss a message or app reminder';

  @override
  String get bulletBluetooth1 =>
      'Scan and sync with external hardware accessories';

  @override
  String get bulletBluetooth2 => 'Enable local peer-to-peer data transfers';

  @override
  String get bulletBluetooth3 => 'Provide premium local connectivity modes';

  @override
  String get bulletContacts1 => 'Find and connect with friends instantly';

  @override
  String get bulletContacts2 => 'Auto-complete recipient contact details';

  @override
  String get bulletContacts3 => 'Share referral codes with direct contacts';

  @override
  String get bulletCalendar1 => 'Sync events and deadlines directly';

  @override
  String get bulletCalendar2 => 'Avoid schedule overlaps and conflicts';

  @override
  String get bulletCalendar3 => 'Never miss your plan dates';

  @override
  String get bulletReminders1 => 'Schedule task-specific push alerts';

  @override
  String get bulletReminders2 => 'Manage critical step checklists';

  @override
  String get bulletReminders3 => 'Receive alarm calls for quick actions';

  @override
  String get bulletStorage1 => 'Store and access documents offline';

  @override
  String get bulletStorage2 => 'Save application cache to run faster';

  @override
  String get bulletStorage3 => 'Import system files and download logs';

  @override
  String get home => 'Home';

  @override
  String get search => 'Search';

  @override
  String get permissions => 'Permissions';

  @override
  String get profile => 'Profile';

  @override
  String get roleBuyerSeller => 'Buyer / Seller';

  @override
  String get roleBuyerSellerDesc =>
      'I buy or sell material and need trucks for transportation.';

  @override
  String get roleTransporterTruckOwner => 'Transporter / Truck Owner';

  @override
  String get roleTransporterTruckOwnerDesc =>
      'I own trucks or provide transport services for material movement.';

  @override
  String get roleTransporter => 'Transporter';

  @override
  String get roleTransporterDesc =>
      'I arrange trucks or provide transport services.';

  @override
  String get roleTruckOwner => 'Truck Owner';

  @override
  String get roleTruckOwnerDesc =>
      'I own trucks and want to list them for transport work movements.';

  @override
  String get roleDriver => 'Driver';

  @override
  String get roleDriverDesc => 'I drive trucks and want to manage my trips.';

  @override
  String get roleAdmin => 'Admin';

  @override
  String get roleAdminDesc => 'I manage the platform and its users.';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageHindi => 'हिंदी';

  @override
  String get chooseFile => 'Choose File';

  @override
  String get selectFromYourFiles => 'Select from your files';

  @override
  String get selectDocument => 'Select a document';

  @override
  String get chooseSource => 'Choose source';

  @override
  String get dealTypeBoth => 'Both';

  @override
  String get dealTypeBuyer => 'Buyer';

  @override
  String get dealTypeSeller => 'Seller';

  @override
  String get dealTypeBothForm => 'Both (Buyers & Sellers)';

  @override
  String get dealTypeBuyerForm => 'Buyer Only';

  @override
  String get dealTypeSellerForm => 'Seller Only';

  @override
  String get dealTypeBothDesc =>
      'Material is available for both cargo procurement demands and seller supplies';

  @override
  String get dealTypeBuyerDesc =>
      'Material is tailored for buyer cargo requirements & RFQs';

  @override
  String get dealTypeSellerDesc =>
      'Material is offered by suppliers and vendors';

  @override
  String get askGuardUp => 'Ask GuardUp';

  @override
  String get askGuardUpWelcomeTitle => 'How can I help?';

  @override
  String get askGuardUpWelcomeSubtitle =>
      'Ask about approvals, bookings, earnings, withdrawals, reviews, reports or where to find something in the admin panel.';

  @override
  String get askGuardUpInputHint => 'Ask GuardUp anything…';

  @override
  String get askGuardUpSend => 'Send';

  @override
  String get askGuardUpThinking => 'Thinking…';

  @override
  String get askGuardUpReplyFailed =>
      'Sorry, I couldn\'t reach Ask GuardUp. Check your connection and try again.';

  @override
  String get askGuardUpNotSavedNotice =>
      'Chats are not saved. Refreshing the page clears them. Check important details on their page.';

  @override
  String get askGuardUpSuggestionOverview => 'Show me a platform overview';

  @override
  String get askGuardUpSuggestionAttention => 'What needs my attention?';

  @override
  String get askGuardUpSuggestionEarnings => 'How much did we earn this month?';

  @override
  String get askGuardUpSuggestionWithdrawals =>
      'Are there any pending withdrawals?';

  @override
  String get askGuardUpSuggestionPending => 'Who is waiting for approval?';

  @override
  String get askGuardUpSuggestionCommission =>
      'Where do I change the commission?';

  @override
  String get askGuardUpSuggestionReports => 'Are there any pending reports?';

  @override
  String get askGuardUpOpen => 'Open';

  @override
  String get askGuardUpViewAll => 'View all';

  @override
  String get askGuardUpRefine => 'Refine with AI';

  @override
  String get askGuardUpNewChat => 'New chat';

  @override
  String get askGuardUpCopy => 'Copy';

  @override
  String get askGuardUpCopied => 'Copied';

  @override
  String reviewDocumentsProgress(int approved, int total) {
    return '$approved of $total documents approved';
  }

  @override
  String get reviewApproveBlocked => 'Approve all documents first';

  @override
  String get reviewReadyToApprove =>
      'All documents approved. Ready to approve.';

  @override
  String get reviewWaitingResubmission =>
      'Waiting for corrections to be resubmitted.';

  @override
  String get reviewNotSubmitted => 'Not submitted for review yet.';

  @override
  String get askGuardUpOpenSettings => 'Open settings';

  @override
  String askGuardUpShowingCount(int shown, int total) {
    return 'Showing $shown of $total';
  }

  @override
  String get assistantSettingsTitle => 'Gemini';

  @override
  String get assistantSettingsDescription =>
      'Used when Ask GuardUp has no ready answer for a question.';

  @override
  String get assistantApiKeyLabel => 'API key';

  @override
  String get assistantApiKeyHint => 'Paste a new key';

  @override
  String get assistantApiKeyMissing =>
      'No key saved. Only the ready answers work.';

  @override
  String get assistantModelLabel => 'Model';

  @override
  String get assistantModelHelp =>
      'For example gemini-3.5-flash-lite or gemini-3.8-flash.';

  @override
  String get assistantSave => 'Save';

  @override
  String get assistantSettingsSaved => 'Ask GuardUp settings saved';

  @override
  String get assistantRemoveKey => 'Remove key';

  @override
  String get assistantRemoveKeyTitle => 'Remove the API key?';

  @override
  String get assistantRemoveKeyMessage =>
      'Ask GuardUp will only give its ready answers until a new key is saved.';

  @override
  String get assistantKeyRemoved => 'API key removed';

  @override
  String get assistantSettingsLoadFailed =>
      'Couldn\'t load the Ask GuardUp settings';

  @override
  String get assistantSettingsNote =>
      'The key is stored encrypted and is never shown again. Use a paid Gemini key: free-tier content is used to improve Google\'s products.';

  @override
  String assistantApiKeySaved(String hint) {
    return 'A key ending in $hint is saved. Leave blank to keep it.';
  }

  @override
  String get shareLocationTitle => 'Share your live location';

  @override
  String shareLocationIntro(String company, String booking) {
    return '$company asked you to share your live location for booking $booking. The customer can see it and can send it to their family. It is only shared until the booking ends.';
  }

  @override
  String shareLocationIntroNoCompany(String booking) {
    return 'You were asked to share your live location for booking $booking. The customer can see it and can send it to their family. It is only shared until the booking ends.';
  }

  @override
  String shareLocationGuardName(String name) {
    return 'Guard: $name';
  }

  @override
  String get shareLocationStart => 'Start sharing';

  @override
  String get shareLocationStop => 'Stop sharing';

  @override
  String get shareLocationRequesting => 'Waiting for location permission…';

  @override
  String get shareLocationSharing => 'Sharing your live location';

  @override
  String get shareLocationKeepOpen =>
      'Keep this page open and your screen on. Sharing stops if you close the page or lock your phone.';

  @override
  String shareLocationLastSent(String time) {
    return 'Last sent $time';
  }

  @override
  String get shareLocationNotSentYet => 'Waiting for your first position…';

  @override
  String get shareLocationSendFailing => 'No connection. Trying again…';

  @override
  String get shareLocationEndedTitle => 'Sharing has ended';

  @override
  String get shareLocationEndedMessage =>
      'This link no longer shares your location. The booking ended, or sharing was paused.';

  @override
  String get shareLocationInvalidTitle => 'Link not valid';

  @override
  String get shareLocationInvalidMessage =>
      'This link is wrong or was replaced. Ask your company for a new one.';

  @override
  String get shareLocationPermissionDenied =>
      'Location permission was blocked. Allow location for this site in your browser settings, then tap Start sharing again.';

  @override
  String get shareLocationServiceDisabled =>
      'Location is turned off. Turn on GPS, then tap Start sharing again.';

  @override
  String get shareLocationLoadFailed =>
      'Couldn\'t open this link. Check your connection and try again.';

  @override
  String get shareLocationRetry => 'Try again';

  @override
  String get locationViewTitle => 'Live location';

  @override
  String get locationViewGuard => 'Bodyguard';

  @override
  String get locationViewShowAll => 'Center the map';

  @override
  String get locationViewWaiting => 'Waiting for the location…';

  @override
  String locationViewUpdated(String time) {
    return 'Updated $time';
  }

  @override
  String get locationViewOffline =>
      'No connection. The location may be out of date. Trying again…';

  @override
  String get locationViewLoadFailed =>
      'Couldn\'t open this link. Check your connection and try again.';

  @override
  String get locationViewPausedTitle => 'Sharing is paused';

  @override
  String get locationViewPausedMessage =>
      'The live location is not being shared right now. This page shows it again as soon as sharing resumes.';

  @override
  String get locationViewEndedTitle => 'This booking has ended';

  @override
  String get locationViewEndedMessage =>
      'The live location is no longer shared.';

  @override
  String get locationViewInvalidTitle => 'This link is no longer valid';

  @override
  String get locationViewInvalidMessage =>
      'It was stopped, or the address is incomplete. Ask the person who sent it for a new one.';
}
