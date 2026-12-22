import '../models/book.dart';

/// Shared taxonomy constants and strictly opt-in Social UI preview samples.
/// Nothing here is ever preloaded into the user's real library, stats, or journal.
class SeedData {
  static const List<String> allGenres = [
    'Fantasy',
    'Sci-Fi',
    'Mystery',
    'Thriller',
    'Literary',
    'Historical Fiction',
    'Romance',
    'Non-Fiction',
    'Biography',
    'Manga',
    'Poetry',
    'Horror',
  ];

  static const List<String> allMoods = [
    'Atmospheric',
    'Reflective',
    'Hopeful',
    'Mysterious',
    'Cozy',
    'Adventurous',
    'Emotional',
    'Witty',
    'Tense',
    'Dark',
  ];

  static const List<String> allTropes = [
    'Found Family',
    'Slow Burn',
    'Dual Timeline',
    'Unreliable Narrator',
    'Epistolary',
    'Closed Circle',
    'Second Chance',
    'Quest Journey',
    'Time Loop',
    'Academic Setting',
  ];

  static const List<String> allContentWarnings = [
    'Grief',
    'Violence',
    'War',
    'Mental Health',
    'Animal Harm',
    'Body Horror',
    'Alcoholism',
  ];

  static const List<String> discoverTopics = [
    'Fantasy',
    'Sci-Fi',
    'Mystery',
    'History',
    'Manga',
    'Classic',
    'Poetry',
    'Biography',
  ];

  static const List<({String code, String label})> supportedLanguages = [
    (code: '', label: 'Any'),
    (code: 'bn', label: 'বাংলা'),
    (code: 'en', label: 'English'),
    (code: 'ja', label: '日本語'),
    (code: 'ko', label: '한국어'),
    (code: 'zh', label: '中文'),
    (code: 'hi', label: 'हिन्दी'),
    (code: 'ar', label: 'العربية'),
    (code: 'fr', label: 'Français'),
    (code: 'es', label: 'Español'),
  ];

  /// Optional UI-only preview items shown ONLY when the user explicitly toggles
  /// "Preview social layout" on the Social tab before connecting a backend server.
  static List<FriendActivity> socialPreviewActivity() => const [
        FriendActivity(
          id: 'preview_a1',
          userName: 'Maya Chen',
          userInitials: 'MC',
          avatarHex: 0xFF2B5243,
          actionLabel: 'finished and rated (preview)',
          bookId: '',
          timestampLabel: '2h ago',
          rating: 5.0,
          comment:
              'Example friend update — once connected to a server, real friends’ ratings and notes appear here.',
          likes: 12,
        ),
        FriendActivity(
          id: 'preview_a2',
          userName: 'Tariq Hassan',
          userInitials: 'TH',
          avatarHex: 0xFFC26242,
          actionLabel: 'posted a spoiler note (preview)',
          bookId: '',
          timestampLabel: 'Yesterday',
          comment:
              'Spoiler blur works cleanly so friends ahead of your chapter never spoil twists.',
          containsSpoilers: true,
          likes: 7,
        ),
      ];

  static List<BuddyRead> socialPreviewBuddyReads() => const [
        BuddyRead(
          id: 'preview_br1',
          bookId: '',
          groupName: 'Sample Buddy Read Group',
          members: ['You', 'Friend A', 'Friend B'],
          myProgressPercent: 40,
          nextMilestonePercent: 60,
          messages: [
            BuddyMessage(
              id: 'pm1',
              authorName: 'Friend A',
              text:
                  'Example milestone chat at 25% — unlocked once your progress passes 25%.',
              milestonePercent: 25,
              timeLabel: '2d ago',
            ),
            BuddyMessage(
              id: 'pm2',
              authorName: 'Friend B',
              text:
                  'This message is locked behind the 60% milestone until you catch up or tap to peek.',
              milestonePercent: 60,
              timeLabel: '3h ago',
            ),
          ],
        ),
      ];
}
