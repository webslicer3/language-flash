enum WordSortOption {
  newestFirst,
  oldestFirst,
  alphabeticalAZ,
  alphabeticalZA,
  easiestFirst,
  hardestFirst,
  random,
}

extension WordSortOptionExtension on WordSortOption {
  String get displayName {
    switch (this) {
      case WordSortOption.newestFirst:
        return 'Newest';
      case WordSortOption.oldestFirst:
        return 'Oldest';
      case WordSortOption.alphabeticalAZ:
        return 'A to Z';
      case WordSortOption.alphabeticalZA:
        return 'Z to A';
      case WordSortOption.easiestFirst:
        return 'Easiest';
      case WordSortOption.hardestFirst:
        return 'Hardest';
      case WordSortOption.random:
        return 'Random';
    }
  }
}

enum QuizDisplayMode {
  wordFirst,
  translationFirst,
  mixed,
}

extension QuizDisplayModeExtension on QuizDisplayMode {
  String get displayName {
    switch (this) {
      case QuizDisplayMode.wordFirst:
        return 'Word First';
      case QuizDisplayMode.translationFirst:
        return 'Translation First';
      case QuizDisplayMode.mixed:
        return 'Mixed';
    }
  }
}

enum QuizMode {
  singlePass,
  infinite,
}

extension QuizModeExtension on QuizMode {
  String get displayName {
    switch (this) {
      case QuizMode.singlePass:
        return 'Single Pass';
      case QuizMode.infinite:
        return 'Infinite';
    }
  }
} 