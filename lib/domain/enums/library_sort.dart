/// How the library grid is ordered.
enum LibrarySort {
  /// Alphabetical by the normalised title, then by id.
  title,

  /// Newest additions first.
  recentlyAdded,

  /// Most recently read first, unread titles after them, then newest on top.
  recentlyRead,

  /// The user's own order, with unordered titles after the ordered ones.
  manual,
}
