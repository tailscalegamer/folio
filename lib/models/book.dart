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
    this.userRating,
    this.communityRating = 4.2,
    this.ratingsCount = 1240,
    this.audioSpeed = 1.0,
    this.customLists = const [],
    this.finishedDate,
    this.recommendedBecause,
    this.inLibrary = true,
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
  final double? userRating; // Half-star increments: 0.5 .. 5.0
  final double communityRating;
  final int ratingsCount;
  final double audioSpeed; // 0.75x .. 2.5x
  final List<String> customLists;
  final DateTime? finishedDate;
  final String? recommendedBecause;
  final bool inLibrary;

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
    BookFormat? format,
    ShelfStatus? shelf,
    int? currentUnit,
    double? userRating,
    bool clearRating = false,
    double? audioSpeed,
    List<String>? customLists,
    DateTime? finishedDate,
    bool? inLibrary,
  }) {
    return Book(
      id: id,
      title: title,
      author: author,
      isbn: isbn,
      format: format ?? this.format,
      shelf: shelf ?? this.shelf,
      totalUnits: totalUnits,
      currentUnit: (currentUnit ?? this.currentUnit).clamp(0, totalUnits),
      genres: genres,
      moods: moods,
      tropes: tropes,
      contentWarnings: contentWarnings,
      pace: pace,
      publicationYear: publicationYear,
      synopsis: synopsis,
      coverPrimaryHex: coverPrimaryHex,
      coverAccentHex: coverAccentHex,
      coverMotif: coverMotif,
      userRating: clearRating ? null : (userRating ?? this.userRating),
      communityRating: communityRating,
      ratingsCount: ratingsCount,
      audioSpeed: audioSpeed ?? this.audioSpeed,
      customLists: customLists ?? this.customLists,
      finishedDate: finishedDate ?? this.finishedDate,
      recommendedBecause: recommendedBecause,
      inLibrary: inLibrary ?? this.inLibrary,
    );
  }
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
