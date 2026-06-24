class Chapter {
  final int id;
  final int subjectId;
  final int number;
  final String title;
  final String content;

  Chapter({
    required this.id,
    required this.subjectId,
    required this.number,
    required this.title,
    required this.content,
  });

  factory Chapter.fromMap(Map<String, dynamic> m) => Chapter(
        id: m['id'] as int,
        subjectId: m['subject_id'] as int,
        number: m['chapter_number'] as int,
        title: m['chapter_title'] as String,
        content: m['content'] as String,
      );
}
