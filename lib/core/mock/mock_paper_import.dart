/// Converts a built [MockPaper] into the OMR/JEE attempt engine's paper
/// model, so a full mock is graded and persisted by the SAME engine - no
/// second grading path.
///
/// Only exactly gradeable questions are accepted: a single-key option answer
/// with options, or an integral numeric answer. Anything else is refused
/// loudly instead of being mis-graded.
library;

import '../import/paper_import.dart';
import '../question/option_order.dart';
import '../question/question.dart';
import 'mock_paper_builder.dart';

/// Whether the attempt engine can grade [question] exactly.
bool isMockGradeable(Question question) {
  final answer = question.answer;
  if (answer is OptionAnswer) {
    return question.options.isNotEmpty && answer.keys.length == 1;
  }
  if (answer is NumericAnswer) {
    final value = answer.value;
    // The OMR/JEE keypad takes digits only: a negative key can never be
    // entered, so such a question must not be sampled into a mock.
    return value.isFinite && value >= 0 && value == value.roundToDouble();
  }
  return false;
}

/// The attempt-engine paper for [paper].
///
/// Throws [ArgumentError] naming the question when the paper contains one the
/// engine cannot grade (the caller must build with [isMockGradeable] as an
/// acceptance filter).
PaperImport mockPaperToImport(MockPaper paper, {String? paperId}) {
  final questions = <PaperQuestion>[];
  for (final section in paper.sections) {
    for (final question in section.questions) {
      if (!isMockGradeable(question)) {
        throw ArgumentError.value(
          question.id,
          'paper',
          'contains a question the attempt engine cannot grade',
        );
      }
      questions.add(_paperQuestion(question));
    }
  }
  return PaperImport(
    paperId: paperId ?? '${paper.pattern.id}-${paper.seed}',
    sourceLabel: '${paper.pattern.label} (seed ${paper.seed})',
    examConfig: paper.pattern.examConfig,
    sittingLabel: 'Full mock',
    durationMin: paper.pattern.duration.inMinutes,
    marks: Marks.standard,
    questions: questions,
  );
}

PaperQuestion _paperQuestion(Question question) {
  final answer = question.answer;
  if (answer is OptionAnswer) {
    final key = answer.keys.single;
    // Same stable rotation Practice shows: the authored key is A-biased, and
    // a mock in stored order would teach "always pick A". The engine grades
    // by position, so the key moves with its option.
    final displayed = displayOptions(question);
    final correctIndex = displayed.indexWhere((d) => d.option.key == key);
    return PaperQuestion(
      stemText: question.stem,
      options: [for (final d in displayed) d.option.text],
      correctKey: correctIndex,
      syllabusItemId: question.chapterId,
      explanation: question.explanation,
      solutionSteps: question.solutionSteps,
    );
  }
  final numeric = answer as NumericAnswer;
  return PaperQuestion(
    stemText: question.stem,
    correctKey: numeric.value.round(),
    syllabusItemId: question.chapterId,
    explanation: question.explanation,
    solutionSteps: question.solutionSteps,
  );
}
