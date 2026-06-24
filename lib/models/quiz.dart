class Quiz {
  final int id;
  final int chapterId;
  final String question;
  final List<String> options;
  final int correctAnswer;

  Quiz({
    required this.id,
    required this.chapterId,
    required this.question,
    required this.options,
    required this.correctAnswer,
  });

  factory Quiz.fromMap(Map<String, dynamic> m) => Quiz(
        id: m['id'] as int,
        chapterId: m['chapter_id'] as int,
        question: m['question'] as String,
        options: List<String>.from(m['options'] as List),
        correctAnswer: m['correct_answer'] as int,
      );
}
