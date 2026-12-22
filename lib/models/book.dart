import 'package:material_ui/material_ui.dart';

enum BookFormat {
  physical,
  ebook,
  audiobook,
  comic,
}

extension BookFormatX on BookFormat {
  String get label {
    switch (this) {
      case BookFormat.physical:
        return 'Physical';
      case BookFormat.ebook:
        return 'E-book';
      case BookFormat.audiobook:
        return 'Audiobook';
      case BookFormat.comic:
        return 'Comic / Manga';
    }
  }

  String get shortLabel {
    switch (this) {
      case BookFormat.physical:
        return 'Print';
      case BookFormat.ebook:
        return 'EPUB';
      case BookFormat.audiobook:
        return 'Audio';
      case BookFormat.comic:
        return 'Manga';
    }
  }

  String get unitLabel {
    switch (this) {
      case BookFormat.physical:
        return 'pages';
      case BookFormat.ebook:
        return 'pages';
      case BookFormat.audiobook:
        return 'mins';
      case BookFormat.comic:
        return 'chapters';
    }
  }

  IconData get icon {
    switch (this) {
      case BookFormat.physical:
        return Icons.menu_book_rounded;
      case BookFormat.ebook:
        return Icons.tablet_mac_rounded;
      case BookFormat.audiobook:
        return Icons.headphones_rounded;
      case BookFormat.comic:
        return Icons.auto_stories_rounded;
    }
  }
}

enum ShelfStatus {
  reading,
  tbr,
  finished,
  dnf,
}

extension ShelfStatusX on ShelfStatus {
  String get label {
    switch (this) {
      case ShelfStatus.reading:
        return 'Reading';
      case ShelfStatus.tbr:
        return 'Want to Read';
      case ShelfStatus.finished:
        return 'Finished';
      case ShelfStatus.dnf:
        return 'DNF';
    }
  }

  String get shortLabel {
    switch (this) {
      case ShelfStatus.reading:
        return 'Reading';
      case ShelfStatus.tbr:
        return 'TBR';
      case ShelfStatus.finished:
        return 'Finished';
      case ShelfStatus.dnf:
        return 'DNF';
    }
  }

  IconData get icon {
    switch (this) {
      case ShelfStatus.reading:
        return Icons.bookmark_rounded;
      case ShelfStatus.tbr:
        return Icons.layers_outlined;
      case ShelfStatus.finished:
        return Icons.check_circle_outline_rounded;
      case ShelfStatus.dnf:
        return Icons.pause_circle_outline_rounded;
    }
  }
}

enum ReadingPace { slow, medium, fast }

extension ReadingPaceX on ReadingPace {
  String get label {
    switch (this) {
      case ReadingPace.slow:
        return 'Slow-burn';
      case ReadingPace.medium:
        return 'Medium';
      case ReadingPace.fast:
        return 'Fast-paced';
    }
  }
}

enum CoverMotif { arch, botanical, orbit, wave, diamond, lantern }

class Book {
  const Book({
    required this.id,
    required this.title,
    required this.author,
    required this.isbn,
    required this.format,
    required this.shelf,
    required this.totalUnits,
    required this.currentUnit,
    required this.genres,
    required this.moods,
    required this.tropes,
    required this.contentWarnings,
    required this.pace,
    required this.publicationYear,
    required this.synopsis,
    required this.coverPrimaryHex,
    required this.coverAccentHex,
    required this.coverMotif,
    this.coverUrl,
    this.userRating,
    this.communityRating = 0.0,
    this.ratingsCount = 0,
    this.audioSpeed = 1.0,
    this.customLists = const [],
    this.finishedDate,
    this.recommendedBecause,
    this.inLibrary = true,
    this.language = '',
    this.originalTitle,
    this.alternateTitles = const [],
    this.sourceProvider,
  });

  final String id;
  final String title;
  final String author;
  final String isbn;
  final BookFormat format;
  final ShelfStatus shelf;
  /// Pages for print/ebook, minutes for audiobook, chapters for comic/manga.
  final int totalUnits;
  final int currentUnit;
  final List<String> genres;
  final List<String> moods;
  final List<String> tropes;
  final List<String> contentWarnings;
  final ReadingPace pace;
  final int publicationYear;
  final String synopsis;
  final int coverPrimaryHex;
  final int coverAccentHex;
  final CoverMotif coverMotif;
  /// Real network cover image URL or offline base64 data URI.
  final String? coverUrl;
  final double? userRating; // Half-star increments: 0.5 .. 5.0
  final double communityRating;
  final int ratingsCount;
  final double audioSpeed; // 0.75x .. 2.5x
  final List<String> customLists;
  final DateTime? finishedDate;
  final String? recommendedBecause;
  final bool inLibrary;
  /// ISO 639-1 language code (e.g., 'en', 'bn', 'ja', 'ko', 'hi', 'ar').
  final String language;
  /// Original script / native title (e.g., Japanese or Bangla original title).
  final String? originalTitle;
  /// Romanized / translated / synonym titles for multilingual search.
  final List<String> alternateTitles;
  /// Metadata origin ('AniList', 'Google Books', 'Open Library', 'Manual').
  final String? sourceProvider;

  double get progress {
    if (totalUnits <= 0) return 0;
    return (currentUnit / totalUnits).clamp(0.0, 1.0);
  }

  int get progressPercent => (progress * 100).round();

  String get progressSummary {
    if (format == BookFormat.audiobook) {
      final remainingMins = (totalUnits - currentUnit).clamp(0, totalUnits);
      final adjustedMins = (remainingMins / audioSpeed).round();
      return '${_formatDuration(currentUnit)} / ${_formatDuration(totalUnits)} · ${_formatDuration(adjustedMins)} left @ ${audioSpeed.toStringAsFixed(audioSpeed == audioSpeed.roundToDouble() ? 0 : 2)}x';
    }
    if (format == BookFormat.comic) {
      return 'Ch. $currentUnit of $totalUnits';
    }
    if (format == BookFormat.ebook) {
      return '$progressPercent% · p. $currentUnit/$totalUnits';
    }
    return 'p. $currentUnit of $totalUnits';
  }

  String get lengthSummary {
    if (format == BookFormat.audiobook) return _formatDuration(totalUnits);
    if (format == BookFormat.comic) return '$totalUnits ch.';
    return '$totalUnits pp.';
  }

  static String _formatDuration(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  Book copyWith({
    String? title,
    String? author,
    String? isbn,
    BookFormat? format,
    ShelfStatus? shelf,
    int? totalUnits,
    int? currentUnit,
    List<String>? genres,
    List<String>? moods,
    List<String>? tropes,
    List<String>? contentWarnings,
    ReadingPace? pace,
    int? publicationYear,
    String? synopsis,
    String? coverUrl,
    bool clearCoverUrl = false,
    double? userRating,
    bool clearRating = false,
    double? audioSpeed,
    List<String>? customLists,
    DateTime? finishedDate,
    bool clearFinishedDate = false,
    bool? inLibrary,
    String? language,
    String? originalTitle,
    bool clearOriginalTitle = false,
    List<String>? alternateTitles,
    String? sourceProvider,
  }) {
    final nextTotal = (totalUnits ?? this.totalUnits).clamp(1, 10000);
    return Book(
      id: id,
      title: title ?? this.title,
      author: author ?? this.author,
      isbn: isbn ?? this.isbn,
      format: format ?? this.format,
      shelf: shelf ?? this.shelf,
      totalUnits: nextTotal,
      currentUnit: (currentUnit ?? this.currentUnit).clamp(0, nextTotal),
      genres: genres ?? this.genres,
      moods: moods ?? this.moods,
      tropes: tropes ?? this.tropes,
      contentWarnings: contentWarnings ?? this.contentWarnings,
      pace: pace ?? this.pace,
      publicationYear: publicationYear ?? this.publicationYear,
      synopsis: synopsis ?? this.synopsis,
      coverPrimaryHex: coverPrimaryHex,
      coverAccentHex: coverAccentHex,
      coverMotif: coverMotif,
      coverUrl: clearCoverUrl ? null : (coverUrl ?? this.coverUrl),
      userRating: clearRating ? null : (userRating ?? this.userRating),
      communityRating: communityRating,
      ratingsCount: ratingsCount,
      audioSpeed: audioSpeed ?? this.audioSpeed,
      customLists: customLists ?? this.customLists,
      finishedDate: clearFinishedDate ? null : (finishedDate ?? this.finishedDate),
      recommendedBecause: recommendedBecause,
      inLibrary: inLibrary ?? this.inLibrary,
      language: language ?? this.language,
      originalTitle: clearOriginalTitle ? null : (originalTitle ?? this.originalTitle),
      alternateTitles: alternateTitles ?? this.alternateTitles,
      sourceProvider: sourceProvider ?? this.sourceProvider,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'isbn': isbn,
        'format': format.index,
        'shelf': shelf.index,
        'totalUnits': totalUnits,
        'currentUnit': currentUnit,
        'genres': genres,
        'moods': moods,
        'tropes': tropes,
        'contentWarnings': contentWarnings,
        'pace': pace.index,
        'publicationYear': publicationYear,
        'synopsis': synopsis,
        'coverPrimaryHex': coverPrimaryHex,
        'coverAccentHex': coverAccentHex,
        'coverMotif': coverMotif.index,
        'coverUrl': coverUrl,
        'userRating': userRating,
        'communityRating': communityRating,
        'ratingsCount': ratingsCount,
        'audioSpeed': audioSpeed,
        'customLists': customLists,
        'finishedDate': finishedDate?.toIso8601String(),
        'recommendedBecause': recommendedBecause,
        'inLibrary': inLibrary,
        'language': language,
        'originalTitle': originalTitle,
        'alternateTitles': alternateTitles,
        'sourceProvider': sourceProvider,
      };

  factory Book.fromJson(Map<String, dynamic> json) => Book(
        id: json['id'] as String,
        title: json['title'] as String,
        author: json['author'] as String,
        isbn: (json['isbn'] as String?) ?? '',
        format: BookFormat.values[
            ((json['format'] as int?) ?? 0).clamp(0, BookFormat.values.length - 1)],
        shelf: ShelfStatus.values[
            ((json['shelf'] as int?) ?? 1).clamp(0, ShelfStatus.values.length - 1)],
        totalUnits: (json['totalUnits'] as int?) ?? 1,
        currentUnit: (json['currentUnit'] as int?) ?? 0,
        genres: List<String>.from(json['genres'] as List? ?? const []),
        moods: List<String>.from(json['moods'] as List? ?? const []),
        tropes: List<String>.from(json['tropes'] as List? ?? const []),
        contentWarnings:
            List<String>.from(json['contentWarnings'] as List? ?? const []),
        pace: ReadingPace.values[
            ((json['pace'] as int?) ?? 1).clamp(0, ReadingPace.values.length - 1)],
        publicationYear: (json['publicationYear'] as int?) ?? 2020,
        synopsis: (json['synopsis'] as String?) ?? '',
        coverPrimaryHex: (json['coverPrimaryHex'] as int?) ?? 0xFF2B5243,
        coverAccentHex: (json['coverAccentHex'] as int?) ?? 0xFFE5C896,
        coverMotif: CoverMotif.values[
            ((json['coverMotif'] as int?) ?? 0).clamp(0, CoverMotif.values.length - 1)],
        coverUrl: json['coverUrl'] as String?,
        userRating: (json['userRating'] as num?)?.toDouble(),
        communityRating: (json['communityRating'] as num?)?.toDouble() ?? 0.0,
        ratingsCount: (json['ratingsCount'] as int?) ?? 0,
        audioSpeed: (json['audioSpeed'] as num?)?.toDouble() ?? 1.0,
        customLists: List<String>.from(json['customLists'] as List? ?? const []),
        finishedDate: json['finishedDate'] != null
            ? DateTime.tryParse(json['finishedDate'] as String)
            : null,
        recommendedBecause: json['recommendedBecause'] as String?,
        inLibrary: (json['inLibrary'] as bool?) ?? true,
        language: (json['language'] as String?) ?? '',
        originalTitle: json['originalTitle'] as String?,
        alternateTitles:
            List<String>.from(json['alternateTitles'] as List? ?? const []),
        sourceProvider: json['sourceProvider'] as String?,
      );
}

class ReadingSession {
  const ReadingSession({
    required this.id,
    required this.bookId,
    required this.date,
    required this.unitsDelta,
    required this.pagesEquivalent,
    required this.minutesSpent,
    required this.format,
  });

  final String id;
  final String bookId;
  final DateTime date;
  final int unitsDelta;
  final int pagesEquivalent;
  final int minutesSpent;
  final BookFormat format;

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookId': bookId,
        'date': date.toIso8601String(),
        'unitsDelta': unitsDelta,
        'pagesEquivalent': pagesEquivalent,
        'minutesSpent': minutesSpent,
        'format': format.index,
      };

  factory ReadingSession.fromJson(Map<String, dynamic> json) => ReadingSession(
        id: json['id'] as String,
        bookId: json['bookId'] as String,
        date: DateTime.parse(json['date'] as String),
        unitsDelta: (json['unitsDelta'] as int?) ?? 0,
        pagesEquivalent: (json['pagesEquivalent'] as int?) ?? 0,
        minutesSpent: (json['minutesSpent'] as int?) ?? 0,
        format: BookFormat.values[
            ((json['format'] as int?) ?? 0).clamp(0, BookFormat.values.length - 1)],
      );
}

class UserProfile {
  const UserProfile({
    this.displayName = 'Reader',
    this.handle = '@reader',
    this.bio = '',
    this.avatarHex = 0xFF2B5243,
    this.preferredFormats = const [BookFormat.physical, BookFormat.ebook],
    this.favoriteGenres = const [],
    this.favoriteMoods = const [],
    this.onboardingCompleted = false,
  });

  final String displayName;
  final String handle;
  final String bio;
  final int avatarHex;
  final List<BookFormat> preferredFormats;
  final List<String> favoriteGenres;
  final List<String> favoriteMoods;
  final bool onboardingCompleted;

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'R';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  UserProfile copyWith({
    String? displayName,
    String? handle,
    String? bio,
    int? avatarHex,
    List<BookFormat>? preferredFormats,
    List<String>? favoriteGenres,
    List<String>? favoriteMoods,
    bool? onboardingCompleted,
  }) {
    return UserProfile(
      displayName: displayName ?? this.displayName,
      handle: handle ?? this.handle,
      bio: bio ?? this.bio,
      avatarHex: avatarHex ?? this.avatarHex,
      preferredFormats: preferredFormats ?? this.preferredFormats,
      favoriteGenres: favoriteGenres ?? this.favoriteGenres,
      favoriteMoods: favoriteMoods ?? this.favoriteMoods,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'displayName': displayName,
        'handle': handle,
        'bio': bio,
        'avatarHex': avatarHex,
        'preferredFormats': preferredFormats.map((f) => f.index).toList(),
        'favoriteGenres': favoriteGenres,
        'favoriteMoods': favoriteMoods,
        'onboardingCompleted': onboardingCompleted,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        displayName: (json['displayName'] as String?) ?? 'Reader',
        handle: (json['handle'] as String?) ?? '@reader',
        bio: (json['bio'] as String?) ?? '',
        avatarHex: (json['avatarHex'] as int?) ?? 0xFF2B5243,
        preferredFormats: (json['preferredFormats'] as List? ?? const [])
            .map((i) => BookFormat.values[
                (i as int).clamp(0, BookFormat.values.length - 1)])
            .toList(),
        favoriteGenres:
            List<String>.from(json['favoriteGenres'] as List? ?? const []),
        favoriteMoods:
            List<String>.from(json['favoriteMoods'] as List? ?? const []),
        onboardingCompleted: (json['onboardingCompleted'] as bool?) ?? false,
      );
}

class QuoteNote {
  const QuoteNote({
    required this.id,
    required this.bookId,
    required this.text,
    required this.locationLabel,
    required this.createdAt,
    this.personalNote = '',
    this.tags = const [],
    this.isPrivate = false,
  });

  final String id;
  final String bookId;
  final String text;
  final String locationLabel;
  final DateTime createdAt;
  final String personalNote;
  final List<String> tags;
  final bool isPrivate;

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookId': bookId,
        'text': text,
        'locationLabel': locationLabel,
        'createdAt': createdAt.toIso8601String(),
        'personalNote': personalNote,
        'tags': tags,
        'isPrivate': isPrivate,
      };

  factory QuoteNote.fromJson(Map<String, dynamic> json) => QuoteNote(
        id: json['id'] as String,
        bookId: json['bookId'] as String,
        text: json['text'] as String,
        locationLabel: json['locationLabel'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        personalNote: (json['personalNote'] as String?) ?? '',
        tags: List<String>.from(json['tags'] as List? ?? const []),
        isPrivate: (json['isPrivate'] as bool?) ?? false,
      );
}

class BookReview {
  const BookReview({
    required this.id,
    required this.bookId,
    required this.reviewerName,
    required this.reviewerHandle,
    required this.rating,
    required this.body,
    required this.moodTags,
    required this.createdAt,
    this.containsSpoilers = false,
    this.likes = 0,
    this.isLocalMine = false,
  });

  final String id;
  final String bookId;
  final String reviewerName;
  final String reviewerHandle;
  final double rating;
  final String body;
  final List<String> moodTags;
  final DateTime createdAt;
  final bool containsSpoilers;
  final int likes;
  final bool isLocalMine;

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookId': bookId,
        'reviewerName': reviewerName,
        'reviewerHandle': reviewerHandle,
        'rating': rating,
        'body': body,
        'moodTags': moodTags,
        'createdAt': createdAt.toIso8601String(),
        'containsSpoilers': containsSpoilers,
        'likes': likes,
        'isLocalMine': isLocalMine,
      };

  factory BookReview.fromJson(Map<String, dynamic> json) => BookReview(
        id: json['id'] as String,
        bookId: json['bookId'] as String,
        reviewerName: (json['reviewerName'] as String?) ?? 'You',
        reviewerHandle: (json['reviewerHandle'] as String?) ?? '@you',
        rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
        body: (json['body'] as String?) ?? '',
        moodTags: List<String>.from(json['moodTags'] as List? ?? const []),
        createdAt: DateTime.parse(json['createdAt'] as String),
        containsSpoilers: (json['containsSpoilers'] as bool?) ?? false,
        likes: (json['likes'] as int?) ?? 0,
        isLocalMine: (json['isLocalMine'] as bool?) ?? false,
      );
}

class FriendActivity {
  const FriendActivity({
    required this.id,
    required this.userName,
    required this.userInitials,
    required this.avatarHex,
    required this.actionLabel,
    required this.bookId,
    required this.timestampLabel,
    this.comment = '',
    this.rating,
    this.containsSpoilers = false,
    this.likes = 0,
    this.likedByMe = false,
  });

  final String id;
  final String userName;
  final String userInitials;
  final int avatarHex;
  final String actionLabel;
  final String bookId;
  final String timestampLabel;
  final String comment;
  final double? rating;
  final bool containsSpoilers;
  final int likes;
  final bool likedByMe;

  FriendActivity copyWith({int? likes, bool? likedByMe}) {
    return FriendActivity(
      id: id,
      userName: userName,
      userInitials: userInitials,
      avatarHex: avatarHex,
      actionLabel: actionLabel,
      bookId: bookId,
      timestampLabel: timestampLabel,
      comment: comment,
      rating: rating,
      containsSpoilers: containsSpoilers,
      likes: likes ?? this.likes,
      likedByMe: likedByMe ?? this.likedByMe,
    );
  }
}

class BuddyMessage {
  const BuddyMessage({
    required this.id,
    required this.authorName,
    required this.text,
    required this.milestonePercent,
    required this.timeLabel,
    this.isMe = false,
  });

  final String id;
  final String authorName;
  final String text;
  final int milestonePercent;
  final String timeLabel;
  final bool isMe;
}

class BuddyRead {
  const BuddyRead({
    required this.id,
    required this.bookId,
    required this.groupName,
    required this.members,
    required this.myProgressPercent,
    required this.nextMilestonePercent,
    required this.messages,
  });

  final String id;
  final String bookId;
  final String groupName;
  final List<String> members;
  final int myProgressPercent;
  final int nextMilestonePercent;
  final List<BuddyMessage> messages;

  BuddyRead copyWith({List<BuddyMessage>? messages, int? myProgressPercent}) {
    return BuddyRead(
      id: id,
      bookId: bookId,
      groupName: groupName,
      members: members,
      myProgressPercent: myProgressPercent ?? this.myProgressPercent,
      nextMilestonePercent: nextMilestonePercent,
      messages: messages ?? this.messages,
    );
  }
}

class ReadingChallenge {
  const ReadingChallenge({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.completed,
    required this.target,
    required this.accentHex,
  });

  final String id;
  final String title;
  final String subtitle;
  final int completed;
  final int target;
  final int accentHex;

  double get progress => target == 0 ? 0 : (completed / target).clamp(0.0, 1.0);
}
