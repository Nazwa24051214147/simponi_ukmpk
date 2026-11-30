import os, re, sys

# Define project root
root = r'C:/Users/LENOVO/Downloads/SIMPONI/simponi_ukmpk/lib'

# Mapping of hardcoded colors to theme constants
replacements = [
    (re.compile(r'Color\(0xFF173B50\)'), 'AppTheme.deepNavy'),
    (re.compile(r'Color\(0xFF176A78\)'), 'AppTheme.teal'),
    (re.compile(r'Color\(0xFFEAF0F8\)'), 'AppTheme.lightGray'),
    # common greys
    (re.compile(r'Color\(0xFFCCCCCC\)'), 'AppTheme.lightGray'),
    (re.compile(r'Color\(0xFF999999\)'), 'AppTheme.lightGray'),
    (re.compile(r'Color\(0xFF777777\)'), 'AppTheme.lightGray'),
    (re.compile(r'Color\(0xFF666666\)'), 'AppTheme.lightGray'),
    (re.compile(r'Color\(0xFFDDDDDD\)'), 'AppTheme.lightGray'),
]

changed_files = []
for subdir, _, files in os.walk(root):
    for f in files:
        if f.endswith('.dart'):
            path = os.path.join(subdir, f)
            with open(path, 'r', encoding='utf-8') as rf:
                content = rf.read()
            new_content = content
            for pattern, repl in replacements:
                new_content = pattern.sub(repl, new_content)
            if new_content != content:
                with open(path, 'w', encoding='utf-8') as wf:
                    wf.write(new_content)
                changed_files.append(path)

print('Replaced colors in files:')
for p in changed_files:
    print(p)
print(f'Total: {len(changed_files)}')
