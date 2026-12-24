class AudioEffectPreset {
  const AudioEffectPreset({
    required this.id,
    required this.name,
    required this.description,
  });

  final String id;
  final String name;
  final String description;
}

class AudioEffectCatalog {
  AudioEffectCatalog._();

  static const List<AudioEffectPreset> values = <AudioEffectPreset>[
    AudioEffectPreset(
      id: 'original',
      name: 'أصلي',
      description: 'الصوت دون معالجة',
    ),
    AudioEffectPreset(
      id: 'echo',
      name: 'صدى',
      description: 'تكرار خفيف للصوت',
    ),
    AudioEffectPreset(
      id: 'reverb',
      name: 'قاعة',
      description: 'انعكاس صوتي واسع',
    ),
    AudioEffectPreset(
      id: 'bass',
      name: 'جهير',
      description: 'تعزيز الترددات المنخفضة',
    ),
    AudioEffectPreset(
      id: 'radio',
      name: 'راديو',
      description: 'نطاق صوتي ضيق بطابع إذاعي',
    ),
    AudioEffectPreset(
      id: 'chorus',
      name: 'جوقة',
      description: 'تأخير متغير يمنح الصوت سماكة واتساعاً.',
    ),
    AudioEffectPreset(
      id: 'telephone',
      name: 'هاتف',
      description: 'نطاق ترددي ضيق بطابع المكالمات الهاتفية.',
    ),
    AudioEffectPreset(
      id: 'robot',
      name: 'روبوت',
      description: 'تعديل حلقي يمنح الصوت طابعاً آلياً.',
    ),
    AudioEffectPreset(
      id: 'distortion',
      name: 'تشويه',
      description: 'تشبع أقوى وحدّة صوتية واضحة.',
    ),
    AudioEffectPreset(
      id: 'vintage',
      name: 'كلاسيكي',
      description: 'دفء وتشبع صوتي خفيف',
    ),
  ];

  static AudioEffectPreset byId(String id) {
    return values.firstWhere(
      (preset) => preset.id == id,
      orElse: () => values.first,
    );
  }
}
