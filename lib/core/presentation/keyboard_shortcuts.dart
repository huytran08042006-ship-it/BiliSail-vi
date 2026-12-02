String shortcutLabel(String key, {bool useAppleLabels = false}) => key
    .split('+')
    .map(
      (part) => switch (part) {
        'Meta' when useAppleLabels => '⌘ Command',
        'Alt' when useAppleLabels => '⌥ Option',
        'BracketLeft' => '[',
        'BracketRight' => ']',
        'Comma' => ',',
        'Period' => '.',
        'MouseBack' => 'Nút bên chuột (phía sau)',
        'MouseForward' => 'Nút bên chuột (chuyển tiếp)',
        _ => part,
      },
    )
    .join('+');
