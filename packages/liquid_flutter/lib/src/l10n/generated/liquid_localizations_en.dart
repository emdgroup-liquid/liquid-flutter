// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'liquid_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class LiquidLocalizationsEn extends LiquidLocalizations {
  LiquidLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get searchAgain => 'Search again';

  @override
  String get search => 'Search...';

  @override
  String get noItemsFound => 'No items found';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get ok => 'OK';

  @override
  String get done => 'Done';

  @override
  String get enterText => 'Enter text';

  @override
  String get refresh => 'Refresh';

  @override
  String get errorOccurred => 'An error occurred';

  @override
  String get failed => 'Failed';

  @override
  String get retry => 'Retry';

  @override
  String retryIn(Object seconds) {
    return 'Retry in ${seconds}s...';
  }

  @override
  String get choose => 'Choose';

  @override
  String get submit => 'Submit';

  @override
  String get selectDate => 'Select date';

  @override
  String get selectTime => 'Select time';

  @override
  String get unknownError => 'An unknown error occurred';

  @override
  String get moreInfo => 'More info';

  @override
  String get errorDetails => 'Error details';

  @override
  String get close => 'Close';

  @override
  String get clearError => 'Clear error';

  @override
  String get loading => 'Loading...';

  @override
  String get loadingRouteDefinitions => 'Loading filters and sort options...';

  @override
  String get detailItemLoading => 'Loading item...';

  @override
  String get detailItemLoadError => 'This item could not be loaded. It may have been deleted or you may not have access.';

  @override
  String get networkError => 'A network error occurred. Please make sure you are connected to the internet and try again.';

  @override
  String get timeoutError => 'The request timed out. Please try again.';

  @override
  String get formatError => 'An error occurred while processing the request. Please try again.';

  @override
  String get createNew => 'Create new';

  @override
  String get delete => 'Delete';

  @override
  String get deleteSelected => 'Delete selected';

  @override
  String get deleting => 'Deleting...';

  @override
  String deleteNItems(num items) {
    String _temp0 = intl.Intl.pluralLogic(
      items,
      locale: localeName,
      other: 'items',
      one: 'item',
    );
    return 'Delete $items $_temp0';
  }

  @override
  String deleteConfirmBody(num items) {
    String _temp0 = intl.Intl.pluralLogic(
      items,
      locale: localeName,
      other: 'items',
      one: 'item',
    );
    return 'Are you sure you want to delete $items $_temp0?';
  }

  @override
  String get edit => 'Edit';

  @override
  String get select => 'Select';

  @override
  String get reorderRow => 'Reorder row';

  @override
  String get filter => 'Filter';

  @override
  String get apply => 'Apply';

  @override
  String get activeFilters => 'Active Filters';

  @override
  String get sort => 'Sort';

  @override
  String get sortAscending => 'ascending';

  @override
  String get sortDescending => 'descending';

  @override
  String get notSorted => 'not sorted';

  @override
  String rowMoved(Object position) {
    return 'Row moved to position $position';
  }

  @override
  String paginationRange(Object start, Object end, Object total) {
    return '$start–$end of $total';
  }

  @override
  String get previousPage => 'Previous page';

  @override
  String get nextPage => 'Next page';

  @override
  String get minimize => 'Minimize';

  @override
  String get maximize => 'Maximize';

  @override
  String get showDrawer => 'Show Sidebar';

  @override
  String get hideDrawer => 'Hide Sidebar';

  @override
  String nItemsSelected(num items) {
    String _temp0 = intl.Intl.pluralLogic(
      items,
      locale: localeName,
      other: 'items',
      one: 'item',
    );
    return '%value% $_temp0 selected';
  }

  @override
  String get clearSelection => 'Clear selection';

  @override
  String get clearSelectionDialogHeader => 'Clear selection?';

  @override
  String clearSelectionBody(Object n) {
    return 'Are you sure you want to discard your selection of $n items?';
  }

  @override
  String get openDrawer => 'Open Sidebar';

  @override
  String get closeDrawer => 'Close Sidebar';

  @override
  String get ctrlListExplanation => 'Select multiple items while holding cmd/ctrl';

  @override
  String get listHidden => 'The list was hidden';

  @override
  String get shiftListExplanation => 'Select a range of items while holding shift';

  @override
  String get copy => 'Copy';

  @override
  String get showSelection => 'Show';

  @override
  String get copiedToClipboard => 'Copied to clipboard';

  @override
  String get discardUnsavedChanges => 'Discard unsaved changes?';

  @override
  String get discard => 'Discard';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get fieldConflictTitle => 'Conflicting changes';

  @override
  String get fieldConflictDescription => 'These fields changed elsewhere while you were editing. Choose which value to keep.';

  @override
  String get fieldConflictKeepAllMine => 'Keep all mine';

  @override
  String get fieldConflictUseAllServer => 'Use all from server';

  @override
  String get fieldConflictKeepMine => 'Keep mine';

  @override
  String get fieldConflictUseServer => 'Use server';

  @override
  String get noItemsMatchFilter => 'No items match your filters';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get save => 'Save';

  @override
  String get saving => 'Saving';

  @override
  String get create => 'Create';

  @override
  String get creating => 'Creating..';

  @override
  String get discardChanges => 'Dicard changes';

  @override
  String get selectRecurrence => 'Select recurrence';

  @override
  String get recurrenceFrequency => 'Frequency';

  @override
  String get recurrenceSecondly => 'Secondly';

  @override
  String get recurrenceMinutely => 'Minutely';

  @override
  String get recurrenceHourly => 'Hourly';

  @override
  String get recurrenceDaily => 'Daily';

  @override
  String get recurrenceWeekly => 'Weekly';

  @override
  String get recurrenceMonthly => 'Monthly';

  @override
  String get recurrenceYearly => 'Yearly';

  @override
  String get recurrenceEvery => 'Every';

  @override
  String recurrenceUnitSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'seconds',
      one: 'second',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'minutes',
      one: 'minute',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hours',
      one: 'hour',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'weeks',
      one: 'week',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'months',
      one: 'month',
    );
    return '$_temp0';
  }

  @override
  String recurrenceUnitYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'years',
      one: 'year',
    );
    return '$_temp0';
  }

  @override
  String get recurrenceOnDay => 'On day';

  @override
  String get recurrenceOnThe => 'On the';

  @override
  String get recurrenceLastDay => 'Last day';

  @override
  String get recurrenceNthFirst => 'First';

  @override
  String get recurrenceNthSecond => 'Second';

  @override
  String get recurrenceNthThird => 'Third';

  @override
  String get recurrenceNthFourth => 'Fourth';

  @override
  String get recurrenceNthLast => 'Last';

  @override
  String get recurrenceEnds => 'Ends';

  @override
  String get recurrenceEndsNever => 'Never';

  @override
  String get recurrenceEndsOn => 'On date';

  @override
  String get recurrenceEndsAfter => 'After';

  @override
  String recurrenceOccurrences(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'occurrences',
      one: 'occurrence',
    );
    return '$_temp0';
  }

  @override
  String get recurrenceNextOccurrences => 'Next occurrences';

  @override
  String get recurrenceUnsupportedHint => 'This rule has parts this picker cannot edit. Saving will drop those parts.';

  @override
  String get recurrenceOn => 'on';

  @override
  String get recurrenceIn => 'in';

  @override
  String get recurrenceUntil => 'until';

  @override
  String recurrenceTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: 'once',
    );
    return '$_temp0';
  }

  @override
  String recurrenceNthOccurrence(String ordinal) {
    return '$ordinal occurrence';
  }

  @override
  String recurrenceLastNthOccurrence(String ordinal) {
    return 'Last ($ordinal)';
  }

  @override
  String get recurrenceViewAllOccurrences => 'View all occurrences';

  @override
  String get recurrenceAllOccurrences => 'All occurrences';

  @override
  String recurrenceShowingFirstN(int count) {
    return 'Showing the first $count occurrences';
  }

  @override
  String recurrenceNMore(int count) {
    return '$count more';
  }

  @override
  String get recurrenceAt => 'At';

  @override
  String get recurrenceHours => 'Hours';

  @override
  String get recurrenceMinutes => 'Minutes';

  @override
  String get recurrenceTimesMatrixHint => 'Every selected hour combines with every selected minute.';

  @override
  String recurrenceAtTimes(String times) {
    return 'at $times';
  }

  @override
  String get selectRecurrences => 'Select recurrences';

  @override
  String get recurrenceAddRule => 'Add rule';

  @override
  String recurrenceRulesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rules',
      one: '1 rule',
      zero: 'No rules',
    );
    return '$_temp0';
  }

  @override
  String get selectDuration => 'Select duration';

  @override
  String get durationHintYears => 'y';

  @override
  String get durationHintMonths => 'mo';

  @override
  String get durationHintWeeks => 'w';

  @override
  String get durationHintDays => 'd';

  @override
  String get durationHintHours => 'h';

  @override
  String get durationHintMinutes => 'm';

  @override
  String get durationHintSeconds => 's';

  @override
  String durationCompactYears(int count) {
    return '${count}y';
  }

  @override
  String durationCompactMonths(int count) {
    return '${count}mo';
  }

  @override
  String durationCompactWeeks(int count) {
    return '${count}w';
  }

  @override
  String durationCompactDays(int count) {
    return '${count}d';
  }

  @override
  String durationCompactHours(int count) {
    return '${count}h';
  }

  @override
  String durationCompactMinutes(int count) {
    return '${count}m';
  }

  @override
  String durationCompactSeconds(int count) {
    return '${count}s';
  }

  @override
  String durationUnitYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'years',
      one: 'year',
    );
    return '$_temp0';
  }

  @override
  String durationUnitMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'months',
      one: 'month',
    );
    return '$_temp0';
  }

  @override
  String durationUnitWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'weeks',
      one: 'week',
    );
    return '$_temp0';
  }

  @override
  String durationUnitDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return '$_temp0';
  }

  @override
  String durationUnitHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hours',
      one: 'hour',
    );
    return '$_temp0';
  }

  @override
  String durationUnitMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'minutes',
      one: 'minute',
    );
    return '$_temp0';
  }

  @override
  String durationUnitSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'seconds',
      one: 'second',
    );
    return '$_temp0';
  }

  @override
  String get logConsoleTitle => 'Log console';

  @override
  String get logConsoleEmptyTitle => 'No log entries yet';

  @override
  String get logConsoleEmptyBody => 'Interactions and diagnostics appear here as they happen.';

  @override
  String get logConsoleFilteredEmptyTitle => 'No entries match the current filter';

  @override
  String get logConsoleFilteredEmptyBody => 'The active filter hides all captured entries.';

  @override
  String get logConsoleClear => 'Clear';

  @override
  String get logConsoleClearConfirmTitle => 'Clear all log entries?';

  @override
  String get logConsoleClearConfirmBody => 'This removes every captured entry from memory and cannot be undone.';

  @override
  String get logConsoleLevelTrace => 'Trace';

  @override
  String get logConsoleLevelDebug => 'Debug';

  @override
  String get logConsoleLevelInfo => 'Info';

  @override
  String get logConsoleLevelWarning => 'Warning';

  @override
  String get logConsoleLevelError => 'Error';

  @override
  String get logConsoleLevelFatal => 'Fatal';

  @override
  String get logConsoleSearchHint => 'Search messages, sources, routes, and components';

  @override
  String get logConsoleLevelFilterLabel => 'Level';

  @override
  String get logConsoleAllLevels => 'All levels';

  @override
  String get logConsoleSourceFilterLabel => 'Source';

  @override
  String get logConsoleAllSources => 'All sources';

  @override
  String get logConsoleRouteFilterLabel => 'Route';

  @override
  String get logConsoleAllRoutes => 'All routes';

  @override
  String get logConsoleComponentFilterLabel => 'Component';

  @override
  String get logConsoleAllComponents => 'All components';

  @override
  String get logConsoleDetailsTitle => 'Log entry';

  @override
  String get logConsoleDetailMessage => 'Message';

  @override
  String get logConsoleDetailTimestamp => 'Timestamp';

  @override
  String get logConsoleDetailLevel => 'Level';

  @override
  String get logConsoleDetailSource => 'Source';

  @override
  String get logConsoleDetailCategory => 'Category';

  @override
  String get logConsoleDetailAction => 'Action';

  @override
  String get logConsoleDetailComponentType => 'Component type';

  @override
  String get logConsoleDetailComponentId => 'Component identity';

  @override
  String get logConsoleDetailRoute => 'Route';

  @override
  String get logConsoleDetailValue => 'Value';

  @override
  String get logConsoleDetailAttributes => 'Attributes';

  @override
  String get logConsoleDetailError => 'Error';

  @override
  String get logConsoleDetailStackTrace => 'Stack trace';

  @override
  String get logConsoleExport => 'Export';

  @override
  String get logConsoleExportTitle => 'Export log entries';

  @override
  String get logConsoleExportWarning => 'Log entries may contain sensitive information. Review the export before sharing it.';

  @override
  String get logConsoleExportScope => 'Only entries matching the current filters are exported.';

  @override
  String get logConsoleExportFormatLabel => 'Format';

  @override
  String get logConsoleExportFormatJson => 'JSON';

  @override
  String get logConsoleExportFormatText => 'Plain text';

  @override
  String get logConsoleExportConfirm => 'Export';
}
