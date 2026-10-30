import 'package:noteloom/domain/entities/note_schema.dart';

class ClassificationResult {
  final NoteCategory category;
  final double confidence; // 0.0 to 1.0

  const ClassificationResult({
    required this.category,
    required this.confidence,
  });
}

class ContentClassifier {
  const ContentClassifier();

  ClassificationResult classifyHeuristic({
    required String title,
    String? description,
    String? bodyText,
    String? transcriptText,
  }) {
    final combined = '$title ${description ?? ""} ${bodyText ?? ""} ${transcriptText ?? ""}'.toLowerCase();

    // 1. Recipe
    final recipeKeywords = [
      'recipe', 'ingredient', 'ingredients', 'cook', 'cooking', 'bake', 'baking',
      'tablespoon', 'teaspoon', 'tsp', 'tbsp', 'cup', 'cups', 'gram', 'grams', 'servings',
      'prep time', 'cook time', 'whisk', 'simmer', 'boil', 'saute', 'masala', 'dish', 'curry'
    ];
    final recipeScore = _countKeywords(combined, recipeKeywords);
    if (recipeScore >= 3) {
      return ClassificationResult(
        category: NoteCategory.recipe,
        confidence: (recipeScore / 5.0).clamp(0.5, 0.95),
      );
    }

    // 2. Tutorial / Code
    final tutorialKeywords = [
      'tutorial', 'how to build', 'how to make', 'code', 'function', 'class', 'github',
      'flutter', 'dart', 'python', 'javascript', 'react', 'api', 'syntax', 'programming',
      'bug', 'fix', 'compile', 'dependency', 'package', 'sdk'
    ];
    final tutorialScore = _countKeywords(combined, tutorialKeywords);
    if (tutorialScore >= 3 || combined.contains('```') || combined.contains('void main()')) {
      return ClassificationResult(
        category: NoteCategory.tutorial,
        confidence: (tutorialScore / 5.0).clamp(0.5, 0.95),
      );
    }

    // 3. Directory / Tool List
    final directoryKeywords = [
      'tools', 'websites', 'apps', 'ai tools', 'directory', 'alternatives',
      'best free', 'top 10', 'resources', 'software', 'platform', 'pricing'
    ];
    final directoryScore = _countKeywords(combined, directoryKeywords);
    if (directoryScore >= 3) {
      return ClassificationResult(
        category: NoteCategory.directory,
        confidence: (directoryScore / 5.0).clamp(0.5, 0.9),
      );
    }

    // 4. Comparison
    final comparisonKeywords = ['vs', 'versus', 'compared to', 'comparison', 'pros and cons', 'difference between'];
    final comparisonScore = _countKeywords(combined, comparisonKeywords);
    if (comparisonScore >= 2) {
      return const ClassificationResult(
        category: NoteCategory.comparison,
        confidence: 0.8,
      );
    }

    // 5. Travel & Tourism
    final travelKeywords = [
      'travel', 'travelling', 'trip', 'itinerary', 'hotel', 'resort', 'flight', 'visit',
      'tourism', 'tourist', 'places to see', 'destination', 'budget', 'packing',
      'explore', 'vacation', 'holiday', 'beach', 'mountain', 'hill station', 'guide',
      'monument', 'temple', 'viewpoint', 'trek', 'hiking', 'visa', 'airport'
    ];
    final travelScore = _countKeywords(combined, travelKeywords);
    if (travelScore >= 2) {
      return ClassificationResult(
        category: NoteCategory.travel,
        confidence: (travelScore / 4.0).clamp(0.6, 0.95),
      );
    }

    // 6. Productivity & Tech Hacks / Windows / Mac
    final productivityKeywords = [
      'productivity', 'habits', 'routine', 'time management', 'workflow', 'pomodoro',
      'hidden feature', 'hidden features', 'windows', 'shortcut', 'shortcuts', 'chrome',
      'ios', 'android feature', 'hack', 'hacks', 'settings', 'trick', 'tricks', 'lifehack'
    ];
    final productivityScore = _countKeywords(combined, productivityKeywords);
    if (productivityScore >= 2) {
      return ClassificationResult(
        category: NoteCategory.productivity,
        confidence: (productivityScore / 4.0).clamp(0.6, 0.95),
      );
    }

    // 7. Educational
    final educationalKeywords = [
      'lecture', 'course', 'explain', 'concept', 'history', 'science', 'math',
      'definition', 'study', 'exam', 'facts', 'why does', 'how does', 'curiosity'
    ];
    final educationalScore = _countKeywords(combined, educationalKeywords);
    if (educationalScore >= 2) {
      return ClassificationResult(
        category: NoteCategory.educational,
        confidence: (educationalScore / 4.0).clamp(0.6, 0.9),
      );
    }

    // 8. Business & Finance
    final businessKeywords = [
      'business', 'startup', 'revenue', 'marketing', 'sales', 'growth', 'finance',
      'roi', 'money', 'invest', 'investing', 'stocks', 'crypto', 'wealth', 'profit'
    ];
    final businessScore = _countKeywords(combined, businessKeywords);
    if (businessScore >= 2) {
      return ClassificationResult(
        category: NoteCategory.business,
        confidence: (businessScore / 4.0).clamp(0.6, 0.9),
      );
    }

    // Default Fallback
    return const ClassificationResult(
      category: NoteCategory.general,
      confidence: 0.4, // Low confidence -> General
    );
  }

  int _countKeywords(String text, List<String> keywords) {
    var count = 0;
    for (final kw in keywords) {
      if (text.contains(kw)) {
        count++;
      }
    }
    return count;
  }
}
