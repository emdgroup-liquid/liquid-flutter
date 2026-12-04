enum LdModalTypeMode {
  /// Dialog on wide screens, sheet below the sheet breakpoint.
  auto,

  /// Always present as a sheet (bottom anchored).
  sheet,

  /// Always present as a centered dialog.
  dialog,

  /// Command palette presentation: a panel on wide screens, a sheet on phones.
  ///
  /// On wide screens the route supplies the modal plumbing (barrier, focus
  /// scope, back button, barrier dismissal) but no visual chrome: no sheet, no
  /// centered dialog, no border, padding or size constraints. The page is
  /// responsible for its own scrim and panel placement, which is what lets one
  /// route host structurally different palettes. The barrier is transparent and
  /// the transition a quick fade, so a blurred scrim inside the page reads as
  /// the backdrop.
  ///
  /// Below the palette breakpoint (760 px, or [LdModalRoute.sheetBreakpoint]
  /// when provided) it falls back to the regular sheet presentation: bottom
  /// anchored, rounded top, standard barrier and drag-to-dismiss. Pages should
  /// render only their panel there, using [LdModalRouteExtension.isInSheet] to
  /// skip their own scrim and placement.
  palette,
}
