// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'liquid_localizations_de.dart';
import 'liquid_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of LiquidLocalizations
/// returned by `LiquidLocalizations.of(context)`.
///
/// Applications need to include `LiquidLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/liquid_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: LiquidLocalizations.localizationsDelegates,
///   supportedLocales: LiquidLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the LiquidLocalizations.supportedLocales
/// property.
abstract class LiquidLocalizations {
  LiquidLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static LiquidLocalizations of(BuildContext context) {
    return Localizations.of<LiquidLocalizations>(context, LiquidLocalizations)!;
  }

  static const LocalizationsDelegate<LiquidLocalizations> delegate = _LiquidLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('de')
  ];

  /// No description provided for @searchAgain.
  ///
  /// In en, this message translates to:
  /// **'Search again'**
  String get searchAgain;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search...'**
  String get search;

  /// No description provided for @noItemsFound.
  ///
  /// In en, this message translates to:
  /// **'No items found'**
  String get noItemsFound;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @enterText.
  ///
  /// In en, this message translates to:
  /// **'Enter text'**
  String get enterText;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @errorOccurred.
  ///
  /// In en, this message translates to:
  /// **'An error occurred'**
  String get errorOccurred;

  /// No description provided for @failed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get failed;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @retryIn.
  ///
  /// In en, this message translates to:
  /// **'Retry in {seconds}s...'**
  String retryIn(Object seconds);

  /// No description provided for @choose.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get choose;

  /// No description provided for @submit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get submit;

  /// No description provided for @selectDate.
  ///
  /// In en, this message translates to:
  /// **'Select date'**
  String get selectDate;

  /// No description provided for @selectTime.
  ///
  /// In en, this message translates to:
  /// **'Select time'**
  String get selectTime;

  /// No description provided for @unknownError.
  ///
  /// In en, this message translates to:
  /// **'An unknown error occurred'**
  String get unknownError;

  /// No description provided for @moreInfo.
  ///
  /// In en, this message translates to:
  /// **'More info'**
  String get moreInfo;

  /// No description provided for @errorDetails.
  ///
  /// In en, this message translates to:
  /// **'Error details'**
  String get errorDetails;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @clearError.
  ///
  /// In en, this message translates to:
  /// **'Clear error'**
  String get clearError;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @loadingRouteDefinitions.
  ///
  /// In en, this message translates to:
  /// **'Loading filters and sort options...'**
  String get loadingRouteDefinitions;

  /// No description provided for @detailItemLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading item...'**
  String get detailItemLoading;

  /// No description provided for @detailItemLoadError.
  ///
  /// In en, this message translates to:
  /// **'This item could not be loaded. It may have been deleted or you may not have access.'**
  String get detailItemLoadError;

  /// No description provided for @networkError.
  ///
  /// In en, this message translates to:
  /// **'A network error occurred. Please make sure you are connected to the internet and try again.'**
  String get networkError;

  /// No description provided for @timeoutError.
  ///
  /// In en, this message translates to:
  /// **'The request timed out. Please try again.'**
  String get timeoutError;

  /// No description provided for @formatError.
  ///
  /// In en, this message translates to:
  /// **'An error occurred while processing the request. Please try again.'**
  String get formatError;

  /// No description provided for @createNew.
  ///
  /// In en, this message translates to:
  /// **'Create new'**
  String get createNew;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteSelected.
  ///
  /// In en, this message translates to:
  /// **'Delete selected'**
  String get deleteSelected;

  /// No description provided for @deleting.
  ///
  /// In en, this message translates to:
  /// **'Deleting...'**
  String get deleting;

  /// No description provided for @deleteNItems.
  ///
  /// In en, this message translates to:
  /// **'Delete {items} {items,plural, =1{item}other{items}}'**
  String deleteNItems(num items);

  /// No description provided for @deleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete {items} {items,plural, =1{item}other{items}}?'**
  String deleteConfirmBody(num items);

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @select.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get select;

  /// No description provided for @reorderRow.
  ///
  /// In en, this message translates to:
  /// **'Reorder row'**
  String get reorderRow;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @activeFilters.
  ///
  /// In en, this message translates to:
  /// **'Active Filters'**
  String get activeFilters;

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @sortAscending.
  ///
  /// In en, this message translates to:
  /// **'ascending'**
  String get sortAscending;

  /// No description provided for @sortDescending.
  ///
  /// In en, this message translates to:
  /// **'descending'**
  String get sortDescending;

  /// No description provided for @notSorted.
  ///
  /// In en, this message translates to:
  /// **'not sorted'**
  String get notSorted;

  /// No description provided for @rowMoved.
  ///
  /// In en, this message translates to:
  /// **'Row moved to position {position}'**
  String rowMoved(Object position);

  /// No description provided for @paginationRange.
  ///
  /// In en, this message translates to:
  /// **'{start}–{end} of {total}'**
  String paginationRange(Object start, Object end, Object total);

  /// No description provided for @previousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get previousPage;

  /// No description provided for @nextPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get nextPage;

  /// No description provided for @minimize.
  ///
  /// In en, this message translates to:
  /// **'Minimize'**
  String get minimize;

  /// No description provided for @maximize.
  ///
  /// In en, this message translates to:
  /// **'Maximize'**
  String get maximize;

  /// No description provided for @showDrawer.
  ///
  /// In en, this message translates to:
  /// **'Show Sidebar'**
  String get showDrawer;

  /// No description provided for @hideDrawer.
  ///
  /// In en, this message translates to:
  /// **'Hide Sidebar'**
  String get hideDrawer;

  /// No description provided for @nItemsSelected.
  ///
  /// In en, this message translates to:
  /// **'%value% {items,plural, =1{item}other{items}} selected'**
  String nItemsSelected(num items);

  /// No description provided for @clearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get clearSelection;

  /// No description provided for @clearSelectionDialogHeader.
  ///
  /// In en, this message translates to:
  /// **'Clear selection?'**
  String get clearSelectionDialogHeader;

  /// No description provided for @clearSelectionBody.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to discard your selection of {n} items?'**
  String clearSelectionBody(Object n);

  /// No description provided for @openDrawer.
  ///
  /// In en, this message translates to:
  /// **'Open Sidebar'**
  String get openDrawer;

  /// No description provided for @closeDrawer.
  ///
  /// In en, this message translates to:
  /// **'Close Sidebar'**
  String get closeDrawer;

  /// No description provided for @ctrlListExplanation.
  ///
  /// In en, this message translates to:
  /// **'Select multiple items while holding cmd/ctrl'**
  String get ctrlListExplanation;

  /// No description provided for @listHidden.
  ///
  /// In en, this message translates to:
  /// **'The list was hidden'**
  String get listHidden;

  /// No description provided for @shiftListExplanation.
  ///
  /// In en, this message translates to:
  /// **'Select a range of items while holding shift'**
  String get shiftListExplanation;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @showSelection.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get showSelection;

  /// No description provided for @copiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get copiedToClipboard;

  /// No description provided for @discardUnsavedChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved changes?'**
  String get discardUnsavedChanges;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @fieldConflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Conflicting changes'**
  String get fieldConflictTitle;

  /// No description provided for @fieldConflictDescription.
  ///
  /// In en, this message translates to:
  /// **'These fields changed elsewhere while you were editing. Choose which value to keep.'**
  String get fieldConflictDescription;

  /// No description provided for @fieldConflictKeepAllMine.
  ///
  /// In en, this message translates to:
  /// **'Keep all mine'**
  String get fieldConflictKeepAllMine;

  /// No description provided for @fieldConflictUseAllServer.
  ///
  /// In en, this message translates to:
  /// **'Use all from server'**
  String get fieldConflictUseAllServer;

  /// No description provided for @fieldConflictKeepMine.
  ///
  /// In en, this message translates to:
  /// **'Keep mine'**
  String get fieldConflictKeepMine;

  /// No description provided for @fieldConflictUseServer.
  ///
  /// In en, this message translates to:
  /// **'Use server'**
  String get fieldConflictUseServer;

  /// No description provided for @noItemsMatchFilter.
  ///
  /// In en, this message translates to:
  /// **'No items match your filters'**
  String get noItemsMatchFilter;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving'**
  String get saving;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @creating.
  ///
  /// In en, this message translates to:
  /// **'Creating..'**
  String get creating;

  /// No description provided for @discardChanges.
  ///
  /// In en, this message translates to:
  /// **'Dicard changes'**
  String get discardChanges;

  /// No description provided for @selectRecurrence.
  ///
  /// In en, this message translates to:
  /// **'Select recurrence'**
  String get selectRecurrence;

  /// No description provided for @recurrenceFrequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get recurrenceFrequency;

  /// No description provided for @recurrenceSecondly.
  ///
  /// In en, this message translates to:
  /// **'Secondly'**
  String get recurrenceSecondly;

  /// No description provided for @recurrenceMinutely.
  ///
  /// In en, this message translates to:
  /// **'Minutely'**
  String get recurrenceMinutely;

  /// No description provided for @recurrenceHourly.
  ///
  /// In en, this message translates to:
  /// **'Hourly'**
  String get recurrenceHourly;

  /// No description provided for @recurrenceDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get recurrenceDaily;

  /// No description provided for @recurrenceWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get recurrenceWeekly;

  /// No description provided for @recurrenceMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get recurrenceMonthly;

  /// No description provided for @recurrenceYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get recurrenceYearly;

  /// No description provided for @recurrenceEvery.
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get recurrenceEvery;

  /// No description provided for @recurrenceUnitSeconds.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{second}other{seconds}}'**
  String recurrenceUnitSeconds(int count);

  /// No description provided for @recurrenceUnitMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{minute}other{minutes}}'**
  String recurrenceUnitMinutes(int count);

  /// No description provided for @recurrenceUnitHours.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{hour}other{hours}}'**
  String recurrenceUnitHours(int count);

  /// No description provided for @recurrenceUnitDays.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{day}other{days}}'**
  String recurrenceUnitDays(int count);

  /// No description provided for @recurrenceUnitWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{week}other{weeks}}'**
  String recurrenceUnitWeeks(int count);

  /// No description provided for @recurrenceUnitMonths.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{month}other{months}}'**
  String recurrenceUnitMonths(int count);

  /// No description provided for @recurrenceUnitYears.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{year}other{years}}'**
  String recurrenceUnitYears(int count);

  /// No description provided for @recurrenceOnDay.
  ///
  /// In en, this message translates to:
  /// **'On day'**
  String get recurrenceOnDay;

  /// No description provided for @recurrenceOnThe.
  ///
  /// In en, this message translates to:
  /// **'On the'**
  String get recurrenceOnThe;

  /// No description provided for @recurrenceLastDay.
  ///
  /// In en, this message translates to:
  /// **'Last day'**
  String get recurrenceLastDay;

  /// No description provided for @recurrenceNthFirst.
  ///
  /// In en, this message translates to:
  /// **'First'**
  String get recurrenceNthFirst;

  /// No description provided for @recurrenceNthSecond.
  ///
  /// In en, this message translates to:
  /// **'Second'**
  String get recurrenceNthSecond;

  /// No description provided for @recurrenceNthThird.
  ///
  /// In en, this message translates to:
  /// **'Third'**
  String get recurrenceNthThird;

  /// No description provided for @recurrenceNthFourth.
  ///
  /// In en, this message translates to:
  /// **'Fourth'**
  String get recurrenceNthFourth;

  /// No description provided for @recurrenceNthLast.
  ///
  /// In en, this message translates to:
  /// **'Last'**
  String get recurrenceNthLast;

  /// No description provided for @recurrenceEnds.
  ///
  /// In en, this message translates to:
  /// **'Ends'**
  String get recurrenceEnds;

  /// No description provided for @recurrenceEndsNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get recurrenceEndsNever;

  /// No description provided for @recurrenceEndsOn.
  ///
  /// In en, this message translates to:
  /// **'On date'**
  String get recurrenceEndsOn;

  /// No description provided for @recurrenceEndsAfter.
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get recurrenceEndsAfter;

  /// No description provided for @recurrenceOccurrences.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{occurrence}other{occurrences}}'**
  String recurrenceOccurrences(int count);

  /// No description provided for @recurrenceNextOccurrences.
  ///
  /// In en, this message translates to:
  /// **'Next occurrences'**
  String get recurrenceNextOccurrences;

  /// No description provided for @recurrenceUnsupportedHint.
  ///
  /// In en, this message translates to:
  /// **'This rule has parts this picker cannot edit. Saving will drop those parts.'**
  String get recurrenceUnsupportedHint;

  /// No description provided for @recurrenceOn.
  ///
  /// In en, this message translates to:
  /// **'on'**
  String get recurrenceOn;

  /// No description provided for @recurrenceIn.
  ///
  /// In en, this message translates to:
  /// **'in'**
  String get recurrenceIn;

  /// No description provided for @recurrenceUntil.
  ///
  /// In en, this message translates to:
  /// **'until'**
  String get recurrenceUntil;

  /// No description provided for @recurrenceTimes.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{once}other{{count} times}}'**
  String recurrenceTimes(int count);

  /// No description provided for @recurrenceNthOccurrence.
  ///
  /// In en, this message translates to:
  /// **'{ordinal} occurrence'**
  String recurrenceNthOccurrence(String ordinal);

  /// No description provided for @recurrenceLastNthOccurrence.
  ///
  /// In en, this message translates to:
  /// **'Last ({ordinal})'**
  String recurrenceLastNthOccurrence(String ordinal);

  /// No description provided for @recurrenceViewAllOccurrences.
  ///
  /// In en, this message translates to:
  /// **'View all occurrences'**
  String get recurrenceViewAllOccurrences;

  /// No description provided for @recurrenceAllOccurrences.
  ///
  /// In en, this message translates to:
  /// **'All occurrences'**
  String get recurrenceAllOccurrences;

  /// No description provided for @recurrenceShowingFirstN.
  ///
  /// In en, this message translates to:
  /// **'Showing the first {count} occurrences'**
  String recurrenceShowingFirstN(int count);

  /// No description provided for @recurrenceNMore.
  ///
  /// In en, this message translates to:
  /// **'{count} more'**
  String recurrenceNMore(int count);

  /// No description provided for @recurrenceAt.
  ///
  /// In en, this message translates to:
  /// **'At'**
  String get recurrenceAt;

  /// No description provided for @recurrenceHours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get recurrenceHours;

  /// No description provided for @recurrenceMinutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get recurrenceMinutes;

  /// No description provided for @recurrenceTimesMatrixHint.
  ///
  /// In en, this message translates to:
  /// **'Every selected hour combines with every selected minute.'**
  String get recurrenceTimesMatrixHint;

  /// No description provided for @recurrenceAtTimes.
  ///
  /// In en, this message translates to:
  /// **'at {times}'**
  String recurrenceAtTimes(String times);

  /// No description provided for @selectRecurrences.
  ///
  /// In en, this message translates to:
  /// **'Select recurrences'**
  String get selectRecurrences;

  /// No description provided for @recurrenceAddRule.
  ///
  /// In en, this message translates to:
  /// **'Add rule'**
  String get recurrenceAddRule;

  /// No description provided for @recurrenceRulesCount.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =0{No rules}=1{1 rule}other{{count} rules}}'**
  String recurrenceRulesCount(int count);

  /// No description provided for @selectDuration.
  ///
  /// In en, this message translates to:
  /// **'Select duration'**
  String get selectDuration;

  /// No description provided for @durationHintYears.
  ///
  /// In en, this message translates to:
  /// **'y'**
  String get durationHintYears;

  /// No description provided for @durationHintMonths.
  ///
  /// In en, this message translates to:
  /// **'mo'**
  String get durationHintMonths;

  /// No description provided for @durationHintWeeks.
  ///
  /// In en, this message translates to:
  /// **'w'**
  String get durationHintWeeks;

  /// No description provided for @durationHintDays.
  ///
  /// In en, this message translates to:
  /// **'d'**
  String get durationHintDays;

  /// No description provided for @durationHintHours.
  ///
  /// In en, this message translates to:
  /// **'h'**
  String get durationHintHours;

  /// No description provided for @durationHintMinutes.
  ///
  /// In en, this message translates to:
  /// **'m'**
  String get durationHintMinutes;

  /// No description provided for @durationHintSeconds.
  ///
  /// In en, this message translates to:
  /// **'s'**
  String get durationHintSeconds;

  /// No description provided for @durationCompactYears.
  ///
  /// In en, this message translates to:
  /// **'{count}y'**
  String durationCompactYears(int count);

  /// No description provided for @durationCompactMonths.
  ///
  /// In en, this message translates to:
  /// **'{count}mo'**
  String durationCompactMonths(int count);

  /// No description provided for @durationCompactWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count}w'**
  String durationCompactWeeks(int count);

  /// No description provided for @durationCompactDays.
  ///
  /// In en, this message translates to:
  /// **'{count}d'**
  String durationCompactDays(int count);

  /// No description provided for @durationCompactHours.
  ///
  /// In en, this message translates to:
  /// **'{count}h'**
  String durationCompactHours(int count);

  /// No description provided for @durationCompactMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count}m'**
  String durationCompactMinutes(int count);

  /// No description provided for @durationCompactSeconds.
  ///
  /// In en, this message translates to:
  /// **'{count}s'**
  String durationCompactSeconds(int count);

  /// No description provided for @durationUnitYears.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{year}other{years}}'**
  String durationUnitYears(int count);

  /// No description provided for @durationUnitMonths.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{month}other{months}}'**
  String durationUnitMonths(int count);

  /// No description provided for @durationUnitWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{week}other{weeks}}'**
  String durationUnitWeeks(int count);

  /// No description provided for @durationUnitDays.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{day}other{days}}'**
  String durationUnitDays(int count);

  /// No description provided for @durationUnitHours.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{hour}other{hours}}'**
  String durationUnitHours(int count);

  /// No description provided for @durationUnitMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{minute}other{minutes}}'**
  String durationUnitMinutes(int count);

  /// No description provided for @durationUnitSeconds.
  ///
  /// In en, this message translates to:
  /// **'{count,plural, =1{second}other{seconds}}'**
  String durationUnitSeconds(int count);

  /// No description provided for @logConsoleTitle.
  ///
  /// In en, this message translates to:
  /// **'Log console'**
  String get logConsoleTitle;

  /// No description provided for @logConsoleEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No log entries yet'**
  String get logConsoleEmptyTitle;

  /// No description provided for @logConsoleEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Interactions and diagnostics appear here as they happen.'**
  String get logConsoleEmptyBody;

  /// No description provided for @logConsoleFilteredEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No entries match the current filter'**
  String get logConsoleFilteredEmptyTitle;

  /// No description provided for @logConsoleFilteredEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'The active filter hides all captured entries.'**
  String get logConsoleFilteredEmptyBody;

  /// No description provided for @logConsoleClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get logConsoleClear;

  /// No description provided for @logConsoleClearConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear all log entries?'**
  String get logConsoleClearConfirmTitle;

  /// No description provided for @logConsoleClearConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This removes every captured entry from memory and cannot be undone.'**
  String get logConsoleClearConfirmBody;

  /// No description provided for @logConsoleLevelTrace.
  ///
  /// In en, this message translates to:
  /// **'Trace'**
  String get logConsoleLevelTrace;

  /// No description provided for @logConsoleLevelDebug.
  ///
  /// In en, this message translates to:
  /// **'Debug'**
  String get logConsoleLevelDebug;

  /// No description provided for @logConsoleLevelInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get logConsoleLevelInfo;

  /// No description provided for @logConsoleLevelWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get logConsoleLevelWarning;

  /// No description provided for @logConsoleLevelError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get logConsoleLevelError;

  /// No description provided for @logConsoleLevelFatal.
  ///
  /// In en, this message translates to:
  /// **'Fatal'**
  String get logConsoleLevelFatal;

  /// No description provided for @logConsoleSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search messages, sources, routes, and components'**
  String get logConsoleSearchHint;

  /// No description provided for @logConsoleLevelFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get logConsoleLevelFilterLabel;

  /// No description provided for @logConsoleAllLevels.
  ///
  /// In en, this message translates to:
  /// **'All levels'**
  String get logConsoleAllLevels;

  /// No description provided for @logConsoleSourceFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get logConsoleSourceFilterLabel;

  /// No description provided for @logConsoleAllSources.
  ///
  /// In en, this message translates to:
  /// **'All sources'**
  String get logConsoleAllSources;

  /// No description provided for @logConsoleRouteFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get logConsoleRouteFilterLabel;

  /// No description provided for @logConsoleAllRoutes.
  ///
  /// In en, this message translates to:
  /// **'All routes'**
  String get logConsoleAllRoutes;

  /// No description provided for @logConsoleComponentFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Component'**
  String get logConsoleComponentFilterLabel;

  /// No description provided for @logConsoleAllComponents.
  ///
  /// In en, this message translates to:
  /// **'All components'**
  String get logConsoleAllComponents;

  /// No description provided for @logConsoleDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Log entry'**
  String get logConsoleDetailsTitle;

  /// No description provided for @logConsoleDetailMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get logConsoleDetailMessage;

  /// No description provided for @logConsoleDetailTimestamp.
  ///
  /// In en, this message translates to:
  /// **'Timestamp'**
  String get logConsoleDetailTimestamp;

  /// No description provided for @logConsoleDetailLevel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get logConsoleDetailLevel;

  /// No description provided for @logConsoleDetailSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get logConsoleDetailSource;

  /// No description provided for @logConsoleDetailCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get logConsoleDetailCategory;

  /// No description provided for @logConsoleDetailAction.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get logConsoleDetailAction;

  /// No description provided for @logConsoleDetailComponentType.
  ///
  /// In en, this message translates to:
  /// **'Component type'**
  String get logConsoleDetailComponentType;

  /// No description provided for @logConsoleDetailComponentId.
  ///
  /// In en, this message translates to:
  /// **'Component identity'**
  String get logConsoleDetailComponentId;

  /// No description provided for @logConsoleDetailRoute.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get logConsoleDetailRoute;

  /// No description provided for @logConsoleDetailValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get logConsoleDetailValue;

  /// No description provided for @logConsoleDetailAttributes.
  ///
  /// In en, this message translates to:
  /// **'Attributes'**
  String get logConsoleDetailAttributes;

  /// No description provided for @logConsoleDetailError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get logConsoleDetailError;

  /// No description provided for @logConsoleDetailStackTrace.
  ///
  /// In en, this message translates to:
  /// **'Stack trace'**
  String get logConsoleDetailStackTrace;

  /// No description provided for @logConsoleExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get logConsoleExport;

  /// No description provided for @logConsoleExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export log entries'**
  String get logConsoleExportTitle;

  /// No description provided for @logConsoleExportWarning.
  ///
  /// In en, this message translates to:
  /// **'Log entries may contain sensitive information. Review the export before sharing it.'**
  String get logConsoleExportWarning;

  /// No description provided for @logConsoleExportScope.
  ///
  /// In en, this message translates to:
  /// **'Only entries matching the current filters are exported.'**
  String get logConsoleExportScope;

  /// No description provided for @logConsoleExportFormatLabel.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get logConsoleExportFormatLabel;

  /// No description provided for @logConsoleExportFormatJson.
  ///
  /// In en, this message translates to:
  /// **'JSON'**
  String get logConsoleExportFormatJson;

  /// No description provided for @logConsoleExportFormatText.
  ///
  /// In en, this message translates to:
  /// **'Plain text'**
  String get logConsoleExportFormatText;

  /// No description provided for @logConsoleExportConfirm.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get logConsoleExportConfirm;
}

class _LiquidLocalizationsDelegate extends LocalizationsDelegate<LiquidLocalizations> {
  const _LiquidLocalizationsDelegate();

  @override
  Future<LiquidLocalizations> load(Locale locale) {
    return SynchronousFuture<LiquidLocalizations>(lookupLiquidLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_LiquidLocalizationsDelegate old) => false;
}

LiquidLocalizations lookupLiquidLocalizations(Locale locale) {


  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de': return LiquidLocalizationsDe();
    case 'en': return LiquidLocalizationsEn();
  }

  throw FlutterError(
    'LiquidLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.'
  );
}
