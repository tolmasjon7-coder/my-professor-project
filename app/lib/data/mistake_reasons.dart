/// Why a Reading question was answered wrongly, as the learner judges it.
enum MistakeReason {
  paraphrase(
    'Didn\'t recognise the paraphrase',
    'The question and the passage said the same thing in different words. '
        'Practise the paraphrase drills: match ideas, not words.',
    'para',
  ),
  falseNotGiven(
    'Mixed up False and Not Given',
    'False means the passage says the opposite; Not Given means it says '
        'nothing about it. Practise the True / False / Not Given drills.',
    'tfng',
  ),
  qualifier(
    'Missed a key word (all, only, some, first…)',
    'Underline qualifiers, numbers, dates and comparisons in every statement '
        'before you read. One word often decides the answer.',
    'tfng',
  ),
  vocabulary(
    'Didn\'t know a word',
    'Add the word to your study list and learn the advanced 7,000–10,000 '
        'words on the Words page.',
    null,
  ),
  location(
    'Couldn\'t find the place in the passage',
    'Scan for names, numbers and capital letters first, and remember that '
        'most question sets follow the order of the passage.',
    null,
  ),
  time(
    'Ran out of time or rushed',
    'Spend about 20 minutes per passage. Skip a hard question, mark it, and '
        'come back to it at the end.',
    null,
  ),
  misread(
    'Misread the question or instructions',
    'Check the word limit ("NO MORE THAN TWO WORDS"), the answer type and '
        'whether it asks about facts (T/F/NG) or opinions (Y/N/NG).',
    null,
  );

  const MistakeReason(this.label, this.advice, this.drill);

  final String label;
  final String advice;

  /// The kind of Reading skills drill that trains this ("para" or "tfng").
  final String? drill;
}
